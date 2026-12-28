# frozen_string_literal: true

require "test_helper"

class FlashTest < TodoTestCase
  def setup
    super
    @session = {}
  end

  # 新しいリクエストとしてメッセージを取り出す
  def take_messages
    messages = []
    Todo::Web::Flash.new(@session).each { |type, message| messages << [type, message] }
    messages
  end

  def test_messages_are_taken_only_once
    flash = Todo::Web::Flash.new(@session)
    flash[:notice] = "作成しました"
    flash["alert"] = "注意"
    assert_equal [["notice", "作成しました"], %w[alert 注意]], take_messages
    assert_empty take_messages
    assert_empty @session
  end

  def test_same_type_is_overwritten
    flash = Todo::Web::Flash.new(@session)
    flash[:notice] = "1"
    flash[:notice] = "2"
    assert_equal [%w[notice 2]], take_messages
  end

  def test_unknown_type_is_rejected
    assert_raises(ArgumentError) { Todo::Web::Flash.new(@session)[:info] = "x" }
    assert_empty @session
  end

  def test_every_type_has_style
    assert_equal Todo::Web::Flash::TYPES, Todo::Web::App::FLASH_STYLES.keys
  end
end
