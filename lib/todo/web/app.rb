# frozen_string_literal: true

require "erubi"
require "sinatra/base"
require_relative "flash"

module Todo
  # Web アプリケーション
  module Web
    # Todo タスクを画面で操作する Sinatra アプリケーション
    class App < Sinatra::Base
      # 画面に表示するステータスの名前
      STATUS_LABELS = {
        "NOT_YET" => "未着手",
        "DONE" => "完了",
        "PENDING" => "保留"
      }.freeze

      # 一覧画面の見出し（ステータスごと。nil は絞り込みなし）
      LIST_TITLES = { nil => "すべてのタスク", **STATUS_LABELS }.freeze

      # ナビゲーションの項目名（ステータスごと。nil は絞り込みなし）
      NAV_LABELS = { nil => "すべて", **STATUS_LABELS }.freeze

      # ステータスのバッジの色（Tailwind CSS のクラス）
      STATUS_COLORS = {
        "NOT_YET" => "bg-sky-100 text-sky-800",
        "DONE" => "bg-green-100 text-green-800",
        "PENDING" => "bg-amber-100 text-amber-800"
      }.freeze

      # Flash メッセージの色（Tailwind CSS のクラス）と、読み上げソフトに伝える役割
      FLASH_STYLES = {
        "notice" => { color: "border-green-300 bg-green-50 text-green-800", role: "status" },
        "alert" => { color: "border-red-300 bg-red-50 text-red-700", role: "alert" }
      }.freeze

      # 一覧画面の並び順の初期値
      DEFAULT_SORT = "newest"

      # 一覧画面の並び順（sort パラメータの値 => 選択欄の表示, 並べ替えの条件）
      SORTS = {
        DEFAULT_SORT => ["新しい順", { id: :desc }],
        "oldest" => ["古い順", { id: :asc }],
        "updated" => ["更新が新しい順", { updated_at: :desc, id: :desc }]
      }.freeze

      # 一覧画面の1ページに表示する件数
      PER_PAGE = 20

      # 起動時の初期ポート番号（Sinatra の初期値）
      DEFAULT_PORT = 4567

      set :root, __dir__
      set :views, File.join(__dir__, "views")
      set :erb, escape_html: true
      set :method_override, true
      set :server, "puma"
      # Flash メッセージを次の画面へ渡すために使う（Cookie は同じホストの他のアプリと名前を分ける）
      set :sessions, key: "todo.session", same_site: :lax

      before do
        @conditions = conditions_from(:filter)
      end

      after do
        ActiveRecord::Base.connection_handler.clear_active_connections!
      end

      helpers do
        # 次に表示する画面で1回だけ出すメッセージ
        #
        # @return [Flash]
        def flash
          @flash ||= Flash.new(session)
        end

        # ナビゲーションの項目（見出し, リンク先, ステータス）
        #
        # @return [Array<Array(String, String, String, nil)>]
        def nav_items
          NAV_LABELS.map do |status, title|
            [title, list_path(@conditions.merge(status: status, page: nil)), status]
          end
        end

        # 一覧画面のパス
        #
        # @param conditions [Hash{Symbol => String, Integer, nil}] 一覧の表示条件（nil の項目は付けない）
        # @return [String]
        def list_path(conditions = @conditions)
          path_with_query("/tasks", conditions)
        end

        # 操作後に同じ一覧へ戻れるように、表示条件を付けたパス
        #
        # @param path [String]
        # @return [String]
        def with_conditions(path)
          path_with_query(path, carried_params)
        end

        # 作成・編集・削除の画面やリクエストに引き継ぐパラメータ
        #
        # タスク自身の status と区別するため、絞り込みのステータスは filter という名前で渡す。
        #
        # @return [Hash{Symbol => String, Integer}]
        def carried_params
          { filter: @conditions[:status], **@conditions.except(:status) }.compact
        end

        # パスにクエリ文字列を付ける
        #
        # @param path [String]
        # @param query [Hash{Symbol => String, Integer, nil}] nil の項目は付けない
        # @return [String]
        def path_with_query(path, query)
          query = query.compact
          query.empty? ? path : "#{path}?#{Rack::Utils.build_query(query)}"
        end

        # フォームの入力欄の枠の色。入力エラーがある欄は赤にする
        #
        # @param task [Task]
        # @param attribute [Symbol] 入力欄の項目名
        # @return [String] Tailwind CSS のクラス
        def field_border(task, attribute)
          task.errors.include?(attribute) ? "border-red-500 focus:outline-2 focus:outline-red-600" : "border-gray-300"
        end

        # 入力欄を説明する要素の id（aria-describedby の値）
        #
        # @param task [Task]
        # @param attribute [Symbol] 入力欄の項目名
        # @param hint_id [String, nil] いつも表示する説明の id
        # @return [String]
        def described_by(task, attribute, hint_id = nil)
          [hint_id, ("#{attribute}-error" if task.errors.include?(attribute))].compact.join(" ")
        end

        # 日時を画面表示用の文字列にする
        #
        # @param time [Time]
        # @return [String]
        def format_time(time)
          time.strftime(CLI::TIME_FORMAT)
        end

        # 日時を一覧用の短い文字列にする（今年なら月日と時刻、それ以外は年月日）
        #
        # @param time [Time]
        # @return [String]
        def format_short_time(time)
          time.strftime(time.year == Time.now.year ? "%m/%d %H:%M" : "%Y/%m/%d")
        end
      end

      get "/" do
        redirect "/tasks"
      end

      # 一覧画面。status が正しい値なら絞り込み、q があれば検索して、sort の順に表示する
      get "/tasks" do
        @conditions = conditions_from(:status)
        @status, @query = @conditions.values_at(:status, :q)
        @sort = @conditions[:sort] || DEFAULT_SORT
        @title = LIST_TITLES.fetch(@status)
        @tasks = Task.order(SORTS.fetch(@sort).last)
        @tasks = @tasks.where(status: @status) if @status
        @tasks = @tasks.search(@query) if @query
        paginate
        erb :index
      end

      get "/tasks/new" do
        @task = Task.new
        erb :new
      end

      post "/tasks" do
        @task = Task.new(name: params[:name], content: params[:content])
        return redirect_to_list("タスク「#{@task.name}」を作成しました", page: nil) if @task.save

        status 422
        erb :new
      end

      get "/tasks/:id/edit" do
        @task = find_task
        erb :edit
      end

      put "/tasks/:id" do
        @task = find_task
        if @task.update(params.slice("name", "content", "status"))
          return redirect_to_list("タスク「#{@task.name}」を更新しました")
        end

        status 422
        erb :edit
      end

      delete "/tasks/:id" do
        task = find_task
        task.destroy!
        redirect_to_list("タスク「#{task.name}」を削除しました")
      end

      not_found do
        @title = "ページが見つかりません"
        erb :not_found
      end

      private

      # パラメータから一覧の表示条件を取り出す。不正な値、空の値、初期値は nil にする
      #
      # @param status_key [Symbol] 絞り込みのステータスが入っているパラメータの名前
      # @return [Hash{Symbol => String, Integer, nil}]
      def conditions_from(status_key)
        status = params[status_key]
        query = params[:q]
        query = query.is_a?(String) ? query.scrub("").gsub(/\A[[:space:]]+|[[:space:]]+\z/, "") : ""
        sort = params[:sort]
        {
          status: (status if Task.statuses.key?(status)),
          q: query.presence,
          sort: (sort if SORTS.key?(sort) && sort != DEFAULT_SORT),
          page: page_from(params[:page])
        }
      end

      # ページ番号のパラメータを数値にする
      #
      # @param value [Object] パラメータの値
      # @return [Integer, nil] 1ページ目、または不正な値なら nil
      def page_from(value)
        page = value.is_a?(String) && value.match?(/\A[0-9]+\z/) ? value.to_i : 1
        page if page > 1
      end

      # 一覧を、表示するページの分だけに絞る。最後のページを超えていたら最後のページにする
      #
      # @return [void]
      def paginate
        @total = @tasks.count
        @total_pages = [@total.ceildiv(PER_PAGE), 1].max
        @page = [@conditions[:page] || 1, @total_pages].min
        @conditions[:page] = (@page if @page > 1)
        @tasks = @tasks.limit(PER_PAGE).offset((@page - 1) * PER_PAGE)
      end

      # 成功メッセージを保存し、元の表示条件の一覧へリダイレクトする
      #
      # @param notice [String] 次の画面に1回だけ表示するメッセージ
      # @param overrides [Hash{Symbol => String, Integer, nil}] 元の一覧から変える表示条件
      # @return [void]
      def redirect_to_list(notice, **overrides)
        flash[:notice] = notice
        redirect list_path(@conditions.merge(overrides))
      end

      # URL の id でタスクを探す。見つからなければ 404 にする
      #
      # @return [Task]
      def find_task
        Task.find_by_input_id(params[:id]) || halt(404)
      end
    end
  end
end
