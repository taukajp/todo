# frozen_string_literal: true

require "io/console"
require "thor"

module Todo
  # todo コマンドの本体
  class CLI < Thor
    # 日時の表示形式
    TIME_FORMAT = "%Y-%m-%d %H:%M:%S"

    # オプションの値が省略されたときの値
    #
    # 指定しないと Thor がオプション名（"name" など）を値にするため、空文字にして入力エラーにする。
    MISSING_VALUE = ""

    # 端末の幅が分からないときに使う桁数
    DEFAULT_TERMINAL_WIDTH = 80

    # 指定できるポート番号の範囲
    PORT_RANGE = (1..65_535)

    # ヘルプを表示するオプション
    HELP_FLAGS = %w[-h --help].freeze

    # コマンドを実行する
    #
    # コマンドの後に -h / --help があれば、実行せずにそのコマンドのヘルプを表示する。
    # "--" より後ろはオプションとして扱わない。
    #
    # @param given_args [Array<String>] コマンドライン引数
    # @param config [Hash] Thor の設定
    # @return [void]
    def self.start(given_args = ARGV, config = {})
      command, *rest = given_args
      flags = rest.take_while { |arg| arg != "--" }
      show_help = command && !command.start_with?("-") && flags.intersect?(HELP_FLAGS)
      super(show_help ? ["help", command] : given_args, config)
    end

    # コマンドが失敗したら終了コード 1 で終わる
    #
    # @return [Boolean]
    def self.exit_on_failure?
      true
    end

    # コマンドの一覧を表示する
    #
    # Thor の表示は見出しが英語で、長い説明を途中で切るため、説明を次の行に置いて全文を表示する。
    #
    # @param shell [Thor::Shell::Basic] 出力先
    # @param _subcommand [Boolean] 使わない（Thor の呼び出しに合わせるため）
    # @return [void]
    def self.help(shell, _subcommand = false)
      shell.say "コマンド:"
      all_commands.values.reject(&:hidden?).sort_by(&:name).each do |command|
        shell.say "  #{banner(command)}"
        shell.say "      #{command.description}"
      end
      shell.say
      shell.say "オプションの説明は「#{basename} help COMMAND」または「#{basename} COMMAND -h」で表示します"
    end

    # 1つのコマンドの使い方を表示する
    #
    # @param shell [Thor::Shell::Basic] 出力先
    # @param command_name [String] コマンド名
    # @return [void]
    def self.command_help(shell, command_name)
      name = normalize_command_name(command_name)
      command = all_commands[name] || handle_no_command_error(name)

      shell.say command.description
      shell.say
      shell.say "使い方:"
      shell.say "  #{banner(command)}"
      print_options(shell, command.options.values)
    end

    # オプションの説明を表示する
    #
    # @param shell [Thor::Shell::Basic] 出力先
    # @param options [Array<Thor::Option>]
    # @return [void]
    def self.print_options(shell, options)
      return if options.empty?

      rows = options.map do |option|
        default = "（初期値: #{option.default}）" if option.default
        [option.usage, "#{option.description}#{default}"]
      end
      shell.say
      shell.say "オプション:"
      shell.print_table(rows, indent: 2)
    end
    private_class_method :print_options

    # コマンドが見つからないときのエラーを発生させる
    #
    # @param name [String] 入力されたコマンド名（Thor が "-" を "_" に置き換えたもの）
    # @return [void]
    # @raise [Thor::Error]
    def self.handle_no_command_error(name, *)
      suggestion = DidYouMean::SpellChecker.new(dictionary: all_commands.keys).correct(name).first
      # "--version" は "__version" として渡されるため、先頭だけ元に戻す
      message = "エラー: コマンド「#{name.sub(/\A_+/) { |mark| "-" * mark.size }}」は見つかりません"
      message += "\nもしかして: #{suggestion}" if suggestion
      raise Thor::Error, "#{message}\nコマンドの一覧は「#{basename} -h」で表示します"
    end

    # 引数の数が合わないときのエラーを発生させる
    #
    # @param command [Thor::Command]
    # @param _error [ArgumentError] 使わない（Thor の呼び出しに合わせるため）
    # @param args [Array<String>] 渡された引数
    # @param arity [Integer] コマンドが受け取る引数の数
    # @return [void]
    # @raise [Thor::InvocationError]
    def self.handle_argument_error(command, _error, args, arity)
      unknown_options = args.grep(/\A-/)
      reason =
        if unknown_options.any?
          "不明なオプションです: #{unknown_options.join(" ")}"
        elsif args.size < arity
          "引数が足りません"
        else
          "余分な引数があります: #{args.drop([arity, 0].max).join(" ")}"
        end
      raise Thor::InvocationError, "エラー: #{reason}\n使い方: #{banner(command)}"
    end

    # ヘルプに表示するコマンド名
    #
    # @return [String]
    def self.basename
      "todo"
    end

    # Thor が用意するコマンドのうち、使わないものを外す
    remove_command :tree

    desc "help [COMMAND]", "コマンドの一覧、または指定したコマンドの使い方を表示する"
    # ヘルプを表示する
    #
    # @param command [String, nil] コマンド名。省略したらコマンドの一覧
    # @param subcommand [Boolean] 使わない（Thor の呼び出しに合わせるため）
    # @return [void]
    def help(command = nil, subcommand = false)
      super
    end

    desc "create -n NAME -c CONTENT", "Todoタスクを作成する（ステータスは NOT_YET）"
    method_option :name, aliases: "-n", type: :string, lazy_default: MISSING_VALUE, desc: "タスク名（140文字以下）"
    method_option :content, aliases: "-c", type: :string, lazy_default: MISSING_VALUE, desc: "内容"
    # Todo タスクを作成する
    #
    # @return [void]
    def create
      task = Task.new(name: options[:name], content: options[:content])
      abort_with(task.errors.full_messages) unless task.save

      Todo.logger.info("作成しました: #{format_task(task)}")
    end

    desc "list [-s STATUS]", "Todoタスクの一覧を表示する（-s 省略時は全件）"
    method_option :status, aliases: "-s", type: :string, lazy_default: MISSING_VALUE, desc: "ステータス（NOT_YET|DONE|PENDING）"
    # Todo タスクの一覧を表示する
    #
    # 端末に出力するときは、端末の幅に合わせて長いタスク名と内容を省略する。
    #
    # @return [void]
    def list
      tasks = Task.order(:id)
      if options[:status]
        abort_with(["ステータスが不正です: #{options[:status]}（#{status_names}）"]) unless Task.statuses.key?(options[:status])
        tasks = tasks.where(status: options[:status])
      end

      return Todo.logger.info("タスクはありません") if tasks.empty?

      TaskTable.new(tasks, width: terminal_width).lines.each { |line| Todo.logger.info(line) }
    end

    desc "update ID [-n NAME] [-c CONTENT] [-s STATUS]", "Todoタスクを更新する（指定した項目だけ）"
    method_option :name, aliases: "-n", type: :string, lazy_default: MISSING_VALUE, desc: "タスク名（140文字以下）"
    method_option :content, aliases: "-c", type: :string, lazy_default: MISSING_VALUE, desc: "内容"
    method_option :status, aliases: "-s", type: :string, lazy_default: MISSING_VALUE, desc: "ステータス（NOT_YET|DONE|PENDING）"
    # Todo タスクを更新する
    #
    # 更新する項目が1つも指定されなければ何もしない。
    #
    # @param id [String] タスクの ID
    # @return [void]
    def update(id)
      task = find_task(id)
      attrs = options.to_h.slice("name", "content", "status")
      return Todo.logger.info("更新する項目が指定されていないため、何もしませんでした") if attrs.empty?

      abort_with(task.errors.full_messages) unless task.update(attrs)

      Todo.logger.info("更新しました: #{format_task(task)}")
    end

    desc "delete ID", "Todoタスクを削除する"
    # Todo タスクを削除する
    #
    # @param id [String] タスクの ID
    # @return [void]
    def delete(id)
      task = find_task(id)
      task.destroy!
      Todo.logger.info("削除しました: #{format_task(task)}")
    end

    desc "server [-p PORT]", "Webアプリケーションを起動する"
    method_option :port, aliases: "-p", type: :string, lazy_default: MISSING_VALUE, default: Web::App::DEFAULT_PORT.to_s, desc: "ポート番号"
    # Web アプリケーションを起動する（Ctrl-C で停止）
    #
    # @return [void]
    def server
      port = options[:port].to_i
      unless options[:port].match?(/\A[0-9]+\z/) && PORT_RANGE.cover?(port)
        abort_with(["ポート番号が不正です: #{options[:port]}（#{PORT_RANGE.min}〜#{PORT_RANGE.max} の整数）"])
      end

      Todo.logger.info("Webアプリケーションを起動します: http://localhost:#{port}/tasks")
      Web::App.run!(port: port)
    rescue Errno::EADDRINUSE
      abort_with(["ポート #{port} は使用中です。-p で別のポート番号を指定してください"])
    rescue Errno::EACCES
      abort_with(["ポート #{port} を使う権限がありません。-p で別のポート番号を指定してください"])
    end

    private

    # ID でタスクを探す。見つからなければエラー終了する
    #
    # @param id [String] タスクの ID
    # @return [Task]
    def find_task(id)
      Task.find_by_input_id(id) || abort_with(["ID #{id} のタスクは見つかりません"])
    end

    # エラーメッセージを出力して終了コード 1 で終了する
    #
    # @param messages [Array<String>] エラーメッセージ
    # @return [void]
    def abort_with(messages)
      messages.each { |message| Todo.logger.error("エラー: #{message}") }
      exit(1)
    end

    # 出力先の端末の幅
    #
    # @return [Integer, nil] 桁数。出力先が端末でなければ nil
    def terminal_width
      return unless $stdout.tty?

      columns = $stdout.winsize.last
      columns.positive? ? columns : DEFAULT_TERMINAL_WIDTH
    end

    # タスクを1行の文字列にする
    #
    # @param task [Task]
    # @return [String]
    def format_task(task)
      "[#{task.id}] #{task.name} (#{task.status}) #{task.content} " \
        "作成: #{task.created_at.strftime(TIME_FORMAT)} 更新: #{task.updated_at.strftime(TIME_FORMAT)}"
    end

    # 指定できるステータスの一覧
    #
    # @return [String]
    def status_names
      Task.statuses.keys.join("|")
    end
  end
end
