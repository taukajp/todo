# frozen_string_literal: true

require "active_record"

module Todo
  # Todo タスク（tasks テーブル）
  #
  # @!attribute [rw] name
  #   @return [String] タスク名（必須、140文字以下）
  # @!attribute [rw] content
  #   @return [String] 内容（必須）
  # @!attribute [rw] status
  #   @return [String] ステータス（NOT_YET / DONE / PENDING）
  # @!attribute [r] created_at
  #   @return [Time] 作成日時
  # @!attribute [r] updated_at
  #   @return [Time] 更新日時
  class Task < ActiveRecord::Base
    self.table_name = "tasks"

    # ステータスと DB に保存する数値の対応
    STATUSES = { NOT_YET: 0, DONE: 1, PENDING: 2 }.freeze

    # タスク名の最大文字数
    NAME_MAX_LENGTH = 140

    enum :status, STATUSES, validate: true, scopes: false, instance_methods: false

    validates :name, presence: true, length: { maximum: NAME_MAX_LENGTH }
    validates :content, presence: true
    validates :status, presence: true

    # タスク名または内容に、指定した文字列を含むタスクを探す
    #
    # "%" と "_" も普通の文字として扱う。英字の大文字と小文字は区別しない。
    #
    # @param text [String] 検索する文字列
    # @return [ActiveRecord::Relation<Task>]
    def self.search(text)
      pattern = "%#{sanitize_sql_like(text)}%"
      where("name LIKE :pattern ESCAPE '\\' OR content LIKE :pattern ESCAPE '\\'", pattern: pattern)
    end

    # 入力された文字列の ID でタスクを探す
    #
    # find_by は "1abc" を 1 とみなすため、半角数字だけの ID に限って検索する。
    #
    # @param id [String] タスクの ID
    # @return [Task, nil] ID が不正、またはタスクが無ければ nil
    def self.find_by_input_id(id)
      find_by(id: id) if id.to_s.match?(/\A[0-9]+\z/)
    end
  end
end
