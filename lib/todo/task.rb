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

    enum :status, STATUSES, validate: true, scopes: false, instance_methods: false

    validates :name, presence: true, length: { maximum: 140 }
    validates :content, presence: true
    validates :status, presence: true
  end
end
