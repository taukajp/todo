# frozen_string_literal: true

require "erubi"
require "sinatra/base"

module Todo
  # Web アプリケーション
  module Web
    # Todo タスクを画面で操作する Sinatra アプリケーション
    class App < Sinatra::Base
      # 一覧画面の見出し（ステータスごと）
      LIST_TITLES = {
        nil => "All Tasks",
        "NOT_YET" => "NOT YET Tasks",
        "DONE" => "DONE Tasks",
        "PENDING" => "PENDING Tasks"
      }.freeze

      # ステータスのバッジの色（Tailwind CSS のクラス）
      STATUS_COLORS = {
        "NOT_YET" => "bg-sky-100 text-sky-800",
        "DONE" => "bg-green-100 text-green-800",
        "PENDING" => "bg-amber-100 text-amber-800"
      }.freeze

      # 起動時の初期ポート番号（Sinatra の初期値）
      DEFAULT_PORT = 4567

      set :root, __dir__
      set :views, File.join(__dir__, "views")
      set :erb, escape_html: true
      set :method_override, true
      set :server, "puma"
      # 成功メッセージを次の画面へ渡すために使う（Cookie は同じホストの他のアプリと名前を分ける）
      set :sessions, key: "todo.session", same_site: :lax

      after do
        ActiveRecord::Base.connection_handler.clear_active_connections!
      end

      helpers do
        # ナビゲーションの項目（見出し, リンク先, ステータス）
        #
        # @return [Array<Array(String, String, String, nil)>]
        def nav_items
          LIST_TITLES.map do |status, title|
            [title, list_path(status), status]
          end
        end

        # 一覧画面のパス
        #
        # @param status [String, nil] 絞り込むステータス。nil なら全件
        # @return [String]
        def list_path(status)
          status ? "/tasks?status=#{status}" : "/tasks"
        end

        # 操作後に戻る一覧の絞り込みを付けたパス
        #
        # @param path [String]
        # @param filter [String, nil] 絞り込んでいるステータス
        # @return [String]
        def with_filter(path, filter)
          filter ? "#{path}?filter=#{filter}" : path
        end

        # 操作後に戻る一覧の絞り込み。不正な値は無視する
        #
        # @return [String, nil]
        def return_filter
          params[:filter] if Task.statuses.key?(params[:filter])
        end

        # 日時を画面表示用の文字列にする
        #
        # @param time [Time]
        # @return [String]
        def format_time(time)
          time.strftime(CLI::TIME_FORMAT)
        end
      end

      get "/" do
        redirect "/tasks"
      end

      # 一覧画面。status が正しい値なら絞り込み、それ以外は全件を、新しい順に表示する
      get "/tasks" do
        @status = Task.statuses.key?(params[:status]) ? params[:status] : nil
        @title = LIST_TITLES.fetch(@status)
        @notice = session.delete(:notice)
        @tasks = Task.order(id: :desc)
        @tasks = @tasks.where(status: @status) if @status
        erb :index
      end

      get "/tasks/new" do
        @task = Task.new
        erb :new
      end

      post "/tasks" do
        @task = Task.new(name: params[:name], content: params[:content])
        return redirect_to_list("タスク「#{@task.name}」を作成しました") if @task.save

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

      # 成功メッセージを保存し、元の絞り込みの一覧へリダイレクトする
      #
      # @param notice [String] 一覧画面に1回だけ表示するメッセージ
      # @return [void]
      def redirect_to_list(notice)
        session[:notice] = notice
        redirect list_path(return_filter)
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
