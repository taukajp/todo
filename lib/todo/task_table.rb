# frozen_string_literal: true

module Todo
  # タスクの一覧を、列をそろえた表にする
  class TaskTable
    # 列の見出し
    HEADERS = %w[ID ステータス タスク名 内容 更新日時].freeze

    # 日時の表示形式
    TIME_FORMAT = "%Y-%m-%d %H:%M"

    # 列の間の空白
    SEPARATOR = "  "

    # 省略したことを表す記号
    ELLIPSIS = "…"

    # 幅を制限するときの、タスク名の最大の桁数
    NAME_WIDTH = 30

    # 幅を制限するときの、内容の最小の桁数
    MIN_CONTENT_WIDTH = 10

    # 端末で2桁分の幅になる文字（漢字・かな・全角記号・絵文字など）
    WIDE_CHAR = /[\u1100-\u115F\u2E80-\u303E\u3041-\uA4CF\uAC00-\uD7A3\uF900-\uFAFF\uFE30-\uFE6F\uFF01-\uFF60\uFFE0-\uFFE6\u{20000}-\u{3FFFD}\p{Emoji_Presentation}]/

    # @param tasks [Enumerable<Task>] 表示するタスク
    # @param width [Integer, nil] 表の幅の目安（桁数）。長いタスク名と内容を省略して収める。nil なら省略しない
    def initialize(tasks, width: nil)
      @tasks = tasks
      @width = width
    end

    # 見出しを含む表の各行
    #
    # @return [Array<String>]
    def lines
      rows = [HEADERS] + @tasks.map { |task| cells(task) }
      rows = shorten(rows) if @width
      widths = column_widths(rows)
      rows.map { |row| format_row(row, widths) }
    end

    private

    # タスクを列ごとの文字列にする
    #
    # @param task [Task]
    # @return [Array<String>]
    def cells(task)
      [task.id.to_s, task.status, one_line(task.name), one_line(task.content), task.updated_at.strftime(TIME_FORMAT)]
    end

    # 改行などの空白や制御文字の並びを、1つの空白にまとめる
    #
    # @param text [String]
    # @return [String]
    def one_line(text)
      text.gsub(/(?:[[:space:]]|[[:cntrl:]])+/, " ").strip
    end

    # タスク名を省略し、残りの幅に収まるように内容を省略する
    #
    # @param rows [Array<Array<String>>]
    # @return [Array<Array<String>>]
    def shorten(rows)
      rows = rows.map { |id, status, name, *rest| [id, status, truncate(name, NAME_WIDTH), *rest] }
      id, status, name, _content, time = column_widths(rows)
      used = id + status + name + time + (SEPARATOR.size * (HEADERS.size - 1))
      content_width = [@width - used, MIN_CONTENT_WIDTH].max
      rows.map { |*head, content, updated_at| [*head, truncate(content, content_width), updated_at] }
    end

    # 列ごとの最大の桁数
    #
    # @param rows [Array<Array<String>>]
    # @return [Array<Integer>]
    def column_widths(rows)
      rows.transpose.map { |column| column.map { |cell| display_width(cell) }.max }
    end

    # 1行分の文字列にする（ID は右寄せ、ほかは左寄せ）
    #
    # @param row [Array<String>]
    # @param widths [Array<Integer>] 列ごとの桁数
    # @return [String]
    def format_row(row, widths)
      row.each_with_index.map do |cell, index|
        padding = " " * (widths[index] - display_width(cell))
        index.zero? ? padding + cell : cell + padding
      end.join(SEPARATOR).rstrip
    end

    # 指定した桁数を超える文字列を省略する
    #
    # @param text [String]
    # @param max [Integer] 最大の桁数
    # @return [String]
    def truncate(text, max)
      return text if display_width(text) <= max

      rest = max - display_width(ELLIPSIS)
      kept = text.each_grapheme_cluster.take_while { |char| (rest -= display_width(char)) >= 0 }
      kept.join.rstrip + ELLIPSIS
    end

    # 端末に表示したときの桁数（全角文字は2桁）
    #
    # @param text [String]
    # @return [Integer]
    def display_width(text)
      text.each_grapheme_cluster.sum { |char| char.match?(WIDE_CHAR) ? 2 : 1 }
    end
  end
end
