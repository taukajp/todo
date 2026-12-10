# frozen_string_literal: true

require "active_support"
require "active_support/i18n"

module Todo
  # 翻訳ファイルの読み込みとロケール設定を担当する
  module Locale
    # 翻訳ファイルを置くディレクトリ
    LOCALE_DIR = File.expand_path("../../config/locales", __dir__)

    # 使用するロケール
    DEFAULT_LOCALE = :ja

    class << self
      # 翻訳ファイルを読み込み、既定のロケールを日本語にする
      #
      # @return [void]
      def setup!
        files = Dir[File.join(LOCALE_DIR, "*.yml")]
        I18n.load_path |= files
        I18n.available_locales = (I18n.available_locales + [DEFAULT_LOCALE]).uniq
        I18n.default_locale = DEFAULT_LOCALE
        I18n.locale = DEFAULT_LOCALE
      end
    end
  end
end
