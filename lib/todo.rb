# frozen_string_literal: true

require_relative "todo/version"
require_relative "todo/logger"
require_relative "todo/locale"
require_relative "todo/database"
require_relative "todo/task"
require_relative "todo/task_table"
require_relative "todo/web/app"
require_relative "todo/cli"

# Todo 管理ツール（CLI と Web）のルート名前空間
module Todo
end

Todo::Locale.setup!
