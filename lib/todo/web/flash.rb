# frozen_string_literal: true

module Todo
  module Web
    # 次に表示する画面で1回だけ出すメッセージ（Rails の Flash に似た仕組み）
    #
    # Rails と違い、入れたメッセージは同じリクエストの画面には出ない。
    #
    # @example
    #   flash[:notice] = "タスクを作成しました"
    #   redirect "/tasks"
    class Flash
      # 使えるメッセージの種類（notice: 成功などのお知らせ, alert: 警告）
      TYPES = %w[notice alert].freeze

      # メッセージを保存するセッションのキー
      SESSION_KEY = "flash"

      # @param session [Hash] リクエストのセッション
      def initialize(session)
        @session = session
      end

      # 次に表示する画面で出すメッセージを入れる
      #
      # @param type [Symbol, String] メッセージの種類
      # @param message [String]
      # @return [void]
      # @raise [ArgumentError] 種類が TYPES にないとき
      def []=(type, message)
        type = type.to_s
        raise ArgumentError, "メッセージの種類が不正です: #{type}" unless TYPES.include?(type)

        @session[SESSION_KEY] = (@session[SESSION_KEY] || {}).merge(type => message)
      end

      # 入っているメッセージをセッションから取り出し、1件ずつブロックに渡す
      #
      # @yieldparam type [String] メッセージの種類
      # @yieldparam message [String]
      # @return [void]
      def each(&block)
        @session.delete(SESSION_KEY)&.each(&block)
      end
    end
  end
end
