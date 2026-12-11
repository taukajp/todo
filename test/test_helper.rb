# frozen_string_literal: true

ENV["TODO_ENV"] = "test"
ENV["APP_ENV"] = "test"

require "minitest/autorun"
require "stringio"
require "todo"

Todo::Database.connect!

# テスト共通の基底クラス
class TodoTestCase < Minitest::Test
  def setup
    Todo::Task.delete_all
    @log = StringIO.new
    Todo.logger = Todo.build_logger(@log)
  end

  # Logger に出力された内容
  #
  # @return [String]
  def output
    @log.string
  end
end
