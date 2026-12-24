# frozen_string_literal: true

require "test_helper"

class TaskTableTest < TodoTestCase
  def create_task(name: "買い物", content: "牛乳を買う", status: "NOT_YET", id: nil)
    time = Time.new(2026, 12, 24, 20, 23, 40)
    Todo::Task.create!(id: id, name: name, content: content, status: status, updated_at: time)
  end

  def lines(width: nil)
    Todo::TaskTable.new(Todo::Task.order(:id), width: width).lines
  end

  def test_columns_are_aligned_with_full_width_characters
    create_task(id: 1, name: "買い物", content: "牛乳", status: "DONE")
    create_task(id: 12, name: "report", content: "ｶﾅとabc")
    assert_equal [
      "ID  ステータス  タスク名  内容     更新日時",
      " 1  DONE        買い物    牛乳     2026-12-24 20:23",
      "12  NOT_YET     report    ｶﾅとabc  2026-12-24 20:23"
    ], lines
  end

  def test_line_breaks_and_control_characters_become_spaces
    create_task(name: "a\nb", content: "牛乳\r\n\n卵\t\e[31mパン")
    assert_equal 2, lines.size
    assert_includes lines.last, "a b"
    assert_includes lines.last, "牛乳 卵 [31mパン"
  end

  def test_long_text_is_truncated_to_width
    create_task(id: 1, name: "あ" * 140, content: "い" * 100)
    # ID 2 + ステータス 10 + タスク名 29 + 更新日時 16 + 列の間 8 = 65 桁。内容は残りの 35 桁
    assert_equal " 1  NOT_YET     #{"あ" * 14}…  #{"い" * 17}…  2026-12-24 20:23", lines(width: 100).last
  end

  def test_content_keeps_minimum_width_on_narrow_terminal
    create_task(content: "abcdefghijklmn")
    assert_includes lines(width: 20).last, "abcdefghi…  "
  end

  def test_short_text_is_not_truncated
    create_task
    assert_equal lines, lines(width: 80)
  end

  def test_combined_characters_are_not_split
    create_task(content: "👨‍👩‍👧" * 10)
    assert_includes lines(width: 20).last, "#{"👨‍👩‍👧" * 4}…"
  end
end
