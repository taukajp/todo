# frozen_string_literal: true

require "test_helper"
require "rack/test"

class WebTest < TodoTestCase
  include Rack::Test::Methods

  def app
    Todo::Web::App
  end

  def create_task(name: "買い物", content: "牛乳を買う", status: "NOT_YET")
    Todo::Task.create!(name: name, content: content, status: status)
  end

  def test_root_redirects_to_tasks
    get "/"
    assert last_response.redirect?
    assert_equal "/tasks", URI(last_response.location).path
  end

  def test_index_shows_all_tasks
    create_task(name: "A")
    create_task(name: "B", status: "DONE")
    get "/tasks"
    assert last_response.ok?
    assert_includes last_response.body, "<h1 class=\"text-2xl font-bold\">All Tasks</h1>"
    assert_includes last_response.body, "A"
    assert_includes last_response.body, "B"
  end

  def test_index_filters_by_status
    create_task(name: "未着手のタスク")
    create_task(name: "完了したタスク", status: "DONE")
    get "/tasks", status: "DONE"
    assert last_response.ok?
    assert_includes last_response.body, "DONE Tasks"
    assert_includes last_response.body, "完了したタスク"
    refute_includes last_response.body, "未着手のタスク"
  end

  def test_index_with_invalid_status_shows_all
    create_task(name: "未着手のタスク")
    get "/tasks", status: "UNKNOWN"
    assert last_response.ok?
    assert_includes last_response.body, "<h1 class=\"text-2xl font-bold\">All Tasks</h1>"
    assert_includes last_response.body, "未着手のタスク"
  end

  def test_index_has_navigation_and_links
    task = create_task
    get "/tasks"
    body = last_response.body
    nav_html = body[%r{<nav.*?</nav>}m]
    nav = ["Todo Application", "All Tasks", "NOT YET Tasks", "DONE Tasks", "PENDING Tasks"]
    positions = nav.map { |label| nav_html.index(label) }
    assert positions.all?, "ナビゲーションの項目がありません"
    assert_equal positions.sort, positions, "ナビゲーションの並び順が違います"
    assert_includes body, 'href="/tasks/new"'
    assert_includes body, "href=\"/tasks/#{task.id}/edit\""
    assert_includes body, 'name="_method" value="DELETE"'
    assert_includes body, "onsubmit=\"return confirm(this.dataset.confirm)\""
  end

  def test_index_is_responsive
    create_task
    get "/tasks"
    body = last_response.body
    assert_includes body, 'name="viewport" content="width=device-width, initial-scale=1"'
    assert_match(/<nav.*?flex-wrap.*?<\/nav>/m, body)
    assert_match(/<table class="block [^"]*lg:table /, body)
    assert_match(/<thead class="hidden lg:table-header-group">/, body)
  end

  def test_index_escapes_html
    create_task(name: "<script>alert(1)</script>")
    get "/tasks"
    refute_includes last_response.body, "<script>alert(1)</script>"
    assert_includes last_response.body, "&lt;script&gt;alert(1)&lt;/script&gt;"
  end

  def test_new
    get "/tasks/new"
    assert last_response.ok?
    assert_includes last_response.body, "タスクの作成"
    assert_includes last_response.body, 'action="/tasks"'
  end

  def test_create
    post "/tasks", name: "掃除", content: "部屋を掃除する"
    assert last_response.redirect?
    assert_equal "/tasks", URI(last_response.location).path
    task = Todo::Task.last
    assert_equal "掃除", task.name
    assert_equal "NOT_YET", task.status
  end

  def test_create_with_errors_shows_messages
    post "/tasks", name: "", content: ""
    assert_equal 422, last_response.status
    assert_includes last_response.body, "タスク名を入力してください"
    assert_includes last_response.body, "内容を入力してください"
    assert_equal 0, Todo::Task.count
  end

  def test_navigation_highlights_only_on_index
    selected = /text-sky-300 font-semibold">All Tasks</
    get "/tasks"
    assert_match selected, last_response.body
    post "/tasks", name: "", content: ""
    assert_equal 422, last_response.status
    refute_match selected, last_response.body
  end

  def test_edit
    task = create_task
    get "/tasks/#{task.id}/edit"
    assert last_response.ok?
    assert_includes last_response.body, "タスクの編集"
    assert_includes last_response.body, 'value="買い物"'
    assert_includes last_response.body, 'name="_method" value="PUT"'
    assert_includes last_response.body, '<option value="NOT_YET" selected>'
  end

  # HTML では <textarea> 直後の改行が1つ無視されるため、内容の改行とは別に1つ必要
  def test_edit_keeps_leading_newline_in_content
    task = create_task(content: "\n牛乳を買う")
    get "/tasks/#{task.id}/edit"
    assert_match %r{<textarea[^>]*>\n\n牛乳を買う</textarea>}, last_response.body
  end

  def test_edit_missing_task_returns_404
    get "/tasks/999/edit"
    assert_equal 404, last_response.status
  end

  def test_update
    task = create_task
    put "/tasks/#{task.id}", name: "掃除", content: "部屋を掃除する", status: "DONE"
    assert last_response.redirect?
    task.reload
    assert_equal "掃除", task.name
    assert_equal "部屋を掃除する", task.content
    assert_equal "DONE", task.status
  end

  def test_update_via_method_override
    task = create_task
    post "/tasks/#{task.id}", _method: "PUT", name: "掃除", content: "部屋", status: "PENDING"
    assert last_response.redirect?
    assert_equal "PENDING", task.reload.status
  end

  def test_update_with_errors_shows_messages
    task = create_task
    put "/tasks/#{task.id}", name: "あ" * 141, content: "内容", status: "UNKNOWN"
    assert_equal 422, last_response.status
    assert_includes last_response.body, "タスク名は140文字以内で入力してください"
    assert_includes last_response.body, "ステータスは NOT_YET|DONE|PENDING のいずれかを指定してください"
    assert_equal "買い物", task.reload.name
  end

  def test_update_missing_task_returns_404
    put "/tasks/999", name: "掃除", content: "内容", status: "DONE"
    assert_equal 404, last_response.status
  end

  def test_delete
    task = create_task
    delete "/tasks/#{task.id}"
    assert last_response.redirect?
    assert_nil Todo::Task.find_by(id: task.id)
  end

  def test_delete_via_method_override
    task = create_task
    post "/tasks/#{task.id}", _method: "DELETE"
    assert last_response.redirect?
    assert_nil Todo::Task.find_by(id: task.id)
  end

  def test_malformed_id_returns_404
    task = create_task
    path = "/tasks/#{task.id}abc"
    get "#{path}/edit"
    assert_equal 404, last_response.status
    put path, status: "DONE"
    assert_equal 404, last_response.status
    delete path
    assert_equal 404, last_response.status
    assert_equal "NOT_YET", task.reload.status
  end

  def test_delete_missing_task_returns_404
    delete "/tasks/999"
    assert_equal 404, last_response.status
  end
end
