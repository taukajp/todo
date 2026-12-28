# frozen_string_literal: true

require "test_helper"

class TaskTest < TodoTestCase
  def build(**attrs)
    Todo::Task.new({ name: "買い物", content: "牛乳を買う" }.merge(attrs))
  end

  def test_valid_task
    assert build.valid?
  end

  def test_default_status_is_not_yet
    task = build
    task.save!
    assert_equal "NOT_YET", task.reload.status
  end

  def test_status_values
    assert_equal({ "NOT_YET" => 0, "DONE" => 1, "PENDING" => 2 }, Todo::Task.statuses)
  end

  def test_name_is_required
    task = build(name: "")
    refute task.valid?
    assert task.errors.added?(:name, :blank)
  end

  def test_name_allows_140_characters
    assert build(name: "あ" * 140).valid?
  end

  def test_name_rejects_141_characters
    task = build(name: "あ" * 141)
    refute task.valid?
    assert task.errors.added?(:name, :too_long, count: 140)
  end

  def test_content_is_required
    task = build(content: nil)
    refute task.valid?
    assert task.errors.added?(:content, :blank)
  end

  def test_status_is_required
    task = build(status: nil)
    refute task.valid?
    assert task.errors.added?(:status, :blank)
  end

  def test_status_rejects_unknown_value
    task = build(status: "UNKNOWN")
    refute task.valid?
    assert_includes task.errors.attribute_names, :status
  end

  def test_error_messages_are_japanese
    task = build(name: "", content: "", status: "UNKNOWN")
    task.valid?
    messages = task.errors.full_messages
    assert_includes messages, "タスク名を入力してください"
    assert_includes messages, "内容を入力してください"
    assert_includes messages, "ステータスは #{Todo::Task.statuses.keys.join("|")} のいずれかを指定してください"
  end

  def test_too_long_message_is_japanese
    task = build(name: "あ" * 141)
    task.valid?
    assert_includes task.errors.full_messages, "タスク名は140文字以内で入力してください"
  end

  def test_search_matches_name_or_content
    name = build(name: "週次レポート", content: "x").tap(&:save!)
    content = build(name: "y", content: "Reportを\n共有").tap(&:save!)
    assert_equal [name], Todo::Task.search("レポ").to_a
    assert_equal [content], Todo::Task.search("report").to_a
    assert_empty Todo::Task.search("牛乳")
  end

  def test_search_treats_wildcards_as_plain_text
    percent = build(name: "達成率100%").tap(&:save!)
    underscore = build(name: "a_b").tap(&:save!)
    backslash = build(name: "c\\d").tap(&:save!)
    build(name: "axb 100").save!
    assert_equal [percent], Todo::Task.search("0%").to_a
    assert_equal [underscore], Todo::Task.search("a_b").to_a
    assert_equal [backslash], Todo::Task.search("c\\d").to_a
    assert_empty Todo::Task.search("' OR 1=1 --")
  end

  def test_find_by_input_id
    task = build
    task.save!
    assert_equal task, Todo::Task.find_by_input_id(task.id.to_s)
    ["#{task.id}abc", "#{task.id}.5", " #{task.id}", "#{task.id}\n", "-#{task.id}", "abc", "", nil].each do |id|
      assert_nil Todo::Task.find_by_input_id(id), "#{id.inspect} でタスクが見つかりました"
    end
  end

  def test_timestamps_are_set
    task = build
    task.save!
    refute_nil task.created_at
    refute_nil task.updated_at
  end
end
