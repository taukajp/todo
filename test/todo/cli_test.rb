# frozen_string_literal: true

require "test_helper"

class CLITest < TodoTestCase
  def run_cli(*args)
    Todo::CLI.start(args)
  end

  # 失敗するコマンドを実行し、終了ステータスを返す
  def run_cli_failure(*args)
    error = assert_raises(SystemExit) { run_cli(*args) }
    error.status
  end

  def create_task(name: "買い物", content: "牛乳を買う", status: "NOT_YET")
    Todo::Task.create!(name: name, content: content, status: status)
  end

  def test_create
    run_cli("create", "-n", "買い物", "-c", "牛乳を買う")

    task = Todo::Task.last
    assert_equal "買い物", task.name
    assert_equal "牛乳を買う", task.content
    assert_equal "NOT_YET", task.status
    assert_match "作成しました: [#{task.id}] 買い物 (NOT_YET) 牛乳を買う", output
  end

  def test_create_with_long_options
    run_cli("create", "--name", "掃除", "--content", "部屋を掃除する")
    assert_equal "掃除", Todo::Task.last.name
  end

  def test_create_without_name_fails
    assert_equal 1, run_cli_failure("create", "-c", "牛乳を買う")
    assert_equal 0, Todo::Task.count
    assert_match "エラー: タスク名を入力してください", output
  end

  def test_create_without_content_fails
    assert_equal 1, run_cli_failure("create", "-n", "買い物")
    assert_equal 0, Todo::Task.count
  end

  def test_create_with_missing_option_value_fails
    assert_equal 1, run_cli_failure("create", "-n", "-c", "牛乳を買う")
    assert_match "エラー: タスク名を入力してください", output
    assert_equal 1, run_cli_failure("create", "-n", "買い物", "-c")
    assert_match "エラー: 内容を入力してください", output
    assert_equal 0, Todo::Task.count
  end

  def test_create_with_too_long_name_fails
    assert_equal 1, run_cli_failure("create", "-n", "あ" * 141, "-c", "内容")
    assert_equal 0, Todo::Task.count
  end

  def test_list_all
    create_task(name: "A")
    create_task(name: "B", status: "DONE")
    run_cli("list")
    assert_match(/NOT_YET +A /, output)
    assert_match(/DONE +B /, output)
  end

  def test_list_filtered_by_status
    create_task(name: "A")
    create_task(name: "B", status: "DONE")
    create_task(name: "C", status: "PENDING")
    run_cli("list", "-s", "DONE")
    assert_match(/DONE +B /, output)
    refute_match(/NOT_YET +A /, output)
    refute_match(/PENDING +C /, output)
  end

  def test_list_with_long_option
    create_task(name: "C", status: "PENDING")
    run_cli("list", "--status", "PENDING")
    assert_match(/PENDING +C /, output)
  end

  def test_list_shows_aligned_table_without_truncation
    create_task(name: "買い物", content: "牛乳\n卵", status: "DONE")
    create_task(name: "A", content: "あ" * 200)
    capture_io { run_cli("list") }
    header, first, second = output.lines(chomp: true)
    assert_match(/ID +ステータス +タスク名 +内容 +更新日時\z/, header)
    assert_includes first, "牛乳 卵"
    assert_includes second, "あ" * 200
  end

  def test_list_truncates_to_terminal_width
    create_task(content: "あ" * 200)
    # 幅が 0 のとき（端末の幅が分からないとき）は 80 桁とみなす
    { 100 => 100, 0 => 80 }.each do |columns, width|
      expected = Todo::TaskTable.new(Todo::Task.all, width: width).lines
      @log.truncate(0)
      @log.rewind
      capture_io do
        $stdout.define_singleton_method(:tty?) { true }
        $stdout.define_singleton_method(:winsize) { [24, columns] }
        run_cli("list")
      end
      assert_equal expected, output.lines(chomp: true)
      assert_includes output, "…"
    end
  end

  def test_list_empty
    run_cli("list")
    assert_match "タスクはありません", output
  end

  def test_list_with_invalid_status_fails
    assert_equal 1, run_cli_failure("list", "-s", "UNKNOWN")
    assert_match "ステータスが不正です", output
  end

  def test_list_with_missing_status_value_fails
    assert_equal 1, run_cli_failure("list", "-s")
    assert_match "ステータスが不正です: （NOT_YET|DONE|PENDING）", output
  end

  def test_update_all_fields
    task = create_task
    run_cli("update", task.id.to_s, "-n", "掃除", "-c", "部屋を掃除する", "-s", "DONE")
    task.reload
    assert_equal "掃除", task.name
    assert_equal "部屋を掃除する", task.content
    assert_equal "DONE", task.status
    assert_match "更新しました", output
  end

  def test_update_only_status
    task = create_task
    run_cli("update", task.id.to_s, "--status", "PENDING")
    task.reload
    assert_equal "PENDING", task.status
    assert_equal "買い物", task.name
  end

  def test_update_without_options_does_nothing
    task = create_task
    before = task.updated_at
    run_cli("update", task.id.to_s)
    assert_equal before, task.reload.updated_at
    assert_match "何もしませんでした", output
  end

  def test_update_with_invalid_status_fails
    task = create_task
    assert_equal 1, run_cli_failure("update", task.id.to_s, "-s", "UNKNOWN")
    assert_equal "NOT_YET", task.reload.status
    assert_match "エラー: ステータスは NOT_YET|DONE|PENDING のいずれかを指定してください", output
  end

  def test_update_with_empty_name_fails
    task = create_task
    assert_equal 1, run_cli_failure("update", task.id.to_s, "-n", "")
    assert_equal "買い物", task.reload.name
  end

  def test_update_with_missing_option_value_fails
    task = create_task
    %w[-n -c -s].each { |flag| assert_equal 1, run_cli_failure("update", task.id.to_s, flag) }
    task.reload
    assert_equal ["買い物", "牛乳を買う", "NOT_YET"], [task.name, task.content, task.status]
  end

  def test_update_with_malformed_id_fails
    task = create_task
    assert_equal 1, run_cli_failure("update", "#{task.id}abc", "-s", "DONE")
    assert_equal "NOT_YET", task.reload.status
    assert_match "ID #{task.id}abc のタスクは見つかりません", output
  end

  def test_update_missing_task_fails
    assert_equal 1, run_cli_failure("update", "999", "-n", "掃除")
    assert_match "ID 999 のタスクは見つかりません", output
  end

  def test_delete
    task = create_task
    run_cli("delete", task.id.to_s)
    assert_nil Todo::Task.find_by(id: task.id)
    assert_match "削除しました", output
  end

  def test_delete_with_malformed_id_fails
    task = create_task
    assert_equal 1, run_cli_failure("delete", "#{task.id}abc")
    assert Todo::Task.exists?(task.id)
    assert_match "ID #{task.id}abc のタスクは見つかりません", output
  end

  def test_delete_missing_task_fails
    assert_equal 1, run_cli_failure("delete", "999")
    assert_match "ID 999 のタスクは見つかりません", output
  end

  def test_server_uses_default_port
    assert_equal({ port: 4567 }, run_server("server"))
    assert_match "http://localhost:4567/tasks", output
  end

  def test_server_with_port_option
    assert_equal({ port: 8080 }, run_server("server", "-p", "8080"))
    assert_equal({ port: 9090 }, run_server("server", "--port", "9090"))
  end

  def test_server_with_port_in_use_fails
    error = assert_raises(SystemExit) { run_server("server", "-p", "8080") { raise Errno::EADDRINUSE } }
    assert_equal 1, error.status
    assert_match "エラー: ポート 8080 は使用中です。-p で別のポート番号を指定してください", output
  end

  def test_server_without_port_permission_fails
    error = assert_raises(SystemExit) { run_server("server", "-p", "80") { raise Errno::EACCES } }
    assert_equal 1, error.status
    assert_match "エラー: ポート 80 を使う権限がありません。-p で別のポート番号を指定してください", output
  end

  def test_server_with_invalid_port_fails
    %w[0 -1 65536 1.5 abc 80a].each do |port|
      error = assert_raises(SystemExit) { run_server("server", "-p", port) { flunk "起動してしまいました" } }
      assert_equal 1, error.status
      assert_match "エラー: ポート番号が不正です: #{port}（1〜65535 の整数）", output
    end
    refute_match "起動します", output
  end

  def test_server_with_missing_port_value_fails
    error = assert_raises(SystemExit) { run_server("server", "-p") { flunk "起動してしまいました" } }
    assert_equal 1, error.status
    assert_match "エラー: ポート番号が不正です: （1〜65535 の整数）", output
  end

  def test_server_accepts_port_range_limits
    [1, 65_535].each { |port| assert_equal({ port: port }, run_server("server", "-p", port.to_s)) }
  end

  # Web::App.run! を差し替えて server コマンドを実行し、渡された引数を返す
  #
  # ブロックを渡すと、run! の中で実行する（起動の失敗を再現するため）。
  def run_server(*args)
    received = nil
    app = Todo::Web::App.singleton_class
    app.define_method(:run!) do |**opts|
      received = opts
      yield if block_given?
    end
    run_cli(*args)
    received
  ensure
    app.remove_method(:run!)
  end

  def test_help
    %w[-h --help].each do |flag|
      out, = capture_io { run_cli(flag) }
      %w[create list update delete server].each { |command| assert_match "todo #{command}", out }
    end
  end

  def test_help_is_japanese_and_not_truncated
    out, = capture_io { run_cli("help") }
    Todo::CLI.all_commands.each_value { |command| assert_includes out, "      #{command.description}\n" }
    refute_match(/Commands:|Describe|tree|\.\.\./, out)
  end

  def test_command_help_is_japanese
    out, = capture_io { run_cli("help", "server") }
    assert_equal <<~HELP, out
      Webアプリケーションを起動する

      使い方:
        todo server [-p PORT]

      オプション:
        -p, [--port=PORT]  ポート番号（初期値: 4567）
    HELP
  end

  # 失敗するコマンドを実行し、標準エラー出力の内容を返す
  def error_output(*args)
    _, err = capture_io { assert_equal 1, run_cli_failure(*args) }
    err
  end

  def test_unknown_command_fails
    expected = <<~ERROR
      エラー: コマンド「lst」は見つかりません
      もしかして: list
      コマンドの一覧は「todo -h」で表示します
    ERROR
    [%w[lst], %w[help lst], %w[lst -h]].each { |args| assert_equal expected, error_output(*args) }
  end

  def test_unknown_command_without_suggestion_fails
    assert_equal <<~ERROR, error_output("--version")
      エラー: コマンド「--version」は見つかりません
      コマンドの一覧は「todo -h」で表示します
    ERROR
  end

  def test_wrong_arguments_fail
    task = create_task
    {
      %w[delete] => ["引数が足りません", "delete ID"],
      ["delete", task.id.to_s, "2", "3"] => ["余分な引数があります: 2 3", "delete ID"],
      %w[create 買い物 -c 牛乳] => ["余分な引数があります: 買い物", "create -n NAME -c CONTENT"],
      %w[list --foo] => ["不明なオプションです: --foo", "list [-s STATUS]"]
    }.each do |args, (reason, usage)|
      assert_equal "エラー: #{reason}\n使い方: todo #{usage}\n", error_output(*args)
    end
    assert_equal [task], Todo::Task.all.to_a
  end

  def test_command_help
    %w[create list update delete server].each do |command|
      expected, = capture_io { run_cli("help", command) }
      assert_match "todo #{command}", expected
      %w[-h --help].each do |flag|
        out, = capture_io { run_cli(command, flag) }
        assert_equal expected, out
      end
    end
  end

  def test_command_help_does_not_run_command
    task = create_task
    capture_io do
      run_cli("delete", task.id.to_s, "--help")
      run_cli("update", task.id.to_s, "-s", "DONE", "-h")
      run_cli("create", "-n", "掃除", "-c", "部屋", "-h")
    end
    assert_equal [task], Todo::Task.all.to_a
    assert_equal "NOT_YET", task.reload.status
  end
end
