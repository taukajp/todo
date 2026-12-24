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

      # 起動時の初期ポート番号（Sinatra の初期値）
      DEFAULT_PORT = 4567

      set :root, __dir__
      set :views, File.join(__dir__, "views")
      set :erb, escape_html: true
      set :method_override, true
      set :server, "puma"

      after do
        ActiveRecord::Base.connection_handler.clear_active_connections!
      end

      helpers do
        # ナビゲーションの項目（見出し, リンク先, ステータス）
        #
        # @return [Array<Array(String, String, String, nil)>]
        def nav_items
          LIST_TITLES.map do |status, title|
            [title, status ? "/tasks?status=#{status}" : "/tasks", status]
          end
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

      # 一覧画面。status が正しい値なら絞り込み、それ以外は全件を表示する
      get "/tasks" do
        @status = Task.statuses.key?(params[:status]) ? params[:status] : nil
        @title = LIST_TITLES.fetch(@status)
        @tasks = Task.order(:id)
        @tasks = @tasks.where(status: @status) if @status
        erb :index
      end

      get "/tasks/new" do
        @task = Task.new
        erb :new
      end

      post "/tasks" do
        @task = Task.new(name: params[:name], content: params[:content])
        return redirect("/tasks") if @task.save

        status 422
        erb :new
      end

      get "/tasks/:id/edit" do
        @task = find_task
        erb :edit
      end

      put "/tasks/:id" do
        @task = find_task
        return redirect("/tasks") if @task.update(params.slice("name", "content", "status"))

        status 422
        erb :edit
      end

      delete "/tasks/:id" do
        find_task.destroy!
        redirect "/tasks"
      end

      not_found do
        @title = "ページが見つかりません"
        erb :not_found
      end

      private

      # URL の id でタスクを探す。見つからなければ 404 にする
      #
      # @return [Task]
      def find_task
        Task.find_by_input_id(params[:id]) || halt(404)
      end
    end
  end
end
