# frozen_string_literal: true

require "logger"

module Todo
  class << self
    # 出力に使う Logger を差し替える（テストで StringIO に向けるときなど）
    #
    # @return [::Logger]
    attr_writer :logger

    # アプリケーション全体で使う Logger
    #
    # メッセージだけを出力する（日時やログレベルは付けない）。
    #
    # @return [::Logger]
    def logger
      @logger ||= build_logger($stdout)
    end

    # メッセージだけを出力する Logger を作る
    #
    # @param io [IO, StringIO] 出力先
    # @return [::Logger]
    def build_logger(io)
      ::Logger.new(io, formatter: proc { |_severity, _time, _progname, msg| "#{msg}\n" })
    end
  end
end
