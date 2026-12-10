# frozen_string_literal: true

require "active_record"
require "fileutils"
require "yaml"

module Todo
  # データベースへの接続とテーブル作成を担当する
  module Database
    # プロジェクトのルートディレクトリ
    ROOT = File.expand_path("../..", __dir__)

    # 接続設定ファイルのパス
    CONFIG_PATH = File.join(ROOT, "config", "database.yml")

    # 環境が指定されないときに使う環境名
    DEFAULT_ENV = "development"

    class << self
      # 現在の環境名
      #
      # @return [String] 環境変数 TODO_ENV の値。未設定なら "development"
      def env
        ENV.fetch("TODO_ENV", DEFAULT_ENV)
      end

      # 指定した環境の接続設定
      #
      # database の相対パスはプロジェクトのルートを起点に絶対パスへ変換する。
      #
      # @param env_name [String] 環境名
      # @return [Hash{String => Object}] Active Record に渡す接続設定
      # @raise [KeyError] 設定ファイルに環境が定義されていないとき
      def config(env_name = env)
        all = YAML.safe_load_file(CONFIG_PATH, aliases: true)
        settings = all.fetch(env_name) do
          raise KeyError, "config/database.yml に環境 '#{env_name}' がありません"
        end
        settings.merge("database" => File.expand_path(settings.fetch("database"), ROOT))
      end

      # データベースに接続し、tasks テーブルが無ければ作成する
      #
      # @param env_name [String] 環境名
      # @return [void]
      def connect!(env_name = env)
        settings = config(env_name)
        FileUtils.mkdir_p(File.dirname(settings["database"]))
        ActiveRecord.default_timezone = :local
        ActiveRecord::Base.establish_connection(settings)
        create_tables
      end

      private

      # tasks テーブルを作成する（既にあれば何もしない）
      #
      # @return [void]
      def create_tables
        ActiveRecord::Base.with_connection do |conn|
          next if conn.table_exists?(:tasks)

          conn.create_table :tasks do |t|
            t.string :name, null: false, limit: 140
            t.text :content, null: false
            t.integer :status, null: false, default: 0
            t.datetime :created_at, null: false
            t.datetime :updated_at, null: false
          end
        end
      end
    end
  end
end
