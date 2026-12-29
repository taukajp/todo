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
    assert_includes last_response.body, "<h1 class=\"text-2xl font-bold\">すべてのタスク</h1>"
    assert_includes last_response.body, "A"
    assert_includes last_response.body, "B"
  end

  def test_common_component_classes_are_defined_in_layout
    get "/tasks"
    style = last_response.body[%r{<style type="text/tailwindcss">.*?</style>}m]
    assert_includes style, "@layer components"
    %w[btn btn-primary btn-outline field badge-required].each { |name| assert_includes style, ".#{name} {" }
    assert_match(%r{<a href="/tasks/new" class="btn btn-primary [^"]*">新規作成</a>}, last_response.body)
  end

  def test_index_shows_newest_first
    ids = %w[DONE NOT_YET DONE].map { |status| create_task(status: status).id }
    get "/tasks"
    assert_equal ids.reverse, listed_ids
    get "/tasks", status: "DONE"
    assert_equal [ids[2], ids[0]], listed_ids
  end

  # 一覧に表示されたタスクの ID（表示順）
  def listed_ids
    last_response.body.scan(%r{href="/tasks/(\d+)/edit}).flatten.map(&:to_i)
  end

  def test_index_filters_by_status
    create_task(name: "未着手のタスク")
    create_task(name: "完了したタスク", status: "DONE")
    get "/tasks", status: "DONE"
    assert last_response.ok?
    assert_includes last_response.body, "<h1 class=\"text-2xl font-bold\">完了</h1>"
    assert_includes last_response.body, "完了したタスク"
    refute_includes last_response.body, "未着手のタスク"
  end

  def test_index_with_invalid_status_shows_all
    create_task(name: "未着手のタスク")
    get "/tasks", status: "UNKNOWN"
    assert last_response.ok?
    assert_includes last_response.body, "<h1 class=\"text-2xl font-bold\">すべてのタスク</h1>"
    assert_includes last_response.body, "未着手のタスク"
  end

  def test_index_has_navigation_and_links
    task = create_task
    get "/tasks"
    body = last_response.body
    nav_html = body[%r{<nav.*?</nav>}m]
    nav = ["Todo Application", "すべて", "未着手", "完了", "保留"]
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
    selected = /<a href="\/tasks" aria-current=page [^>]*>すべて</
    get "/tasks"
    assert_match selected, last_response.body
    assert_equal 1, last_response.body.scan("aria-current").size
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

  def location
    URI(last_response.location).request_uri
  end

  def test_index_links_keep_filter
    task = create_task(status: "DONE")
    get "/tasks", status: "DONE"
    assert_includes last_response.body, 'href="/tasks/new?filter=DONE"'
    assert_includes last_response.body, "href=\"/tasks/#{task.id}/edit?filter=DONE\""
    assert_includes last_response.body, '<input type="hidden" name="filter" value="DONE">'
    get "/tasks"
    refute_includes last_response.body, "filter"
  end

  def test_index_shows_short_updated_time_only
    now = Time.now
    task = create_task
    task.update_columns(updated_at: Time.new(now.year, 3, 4, 5, 6, 7), created_at: Time.new(2001, 2, 3))
    get "/tasks"
    assert_match(/<time [^>]*title="#{now.year}-03-04 05:06:07">03\/04 05:06</, last_response.body)
    refute_includes last_response.body, "作成日時"
    task.update_columns(updated_at: Time.new(now.year - 1, 3, 4, 5, 6, 7))
    get "/tasks"
    assert_includes last_response.body, ">#{now.year - 1}/03/04<"
  end

  def test_edit_shows_created_and_updated_time
    task = create_task
    task.update_columns(created_at: Time.new(2001, 2, 3, 4, 5, 6), updated_at: Time.new(2002, 3, 4, 5, 6, 7))
    get "/tasks/#{task.id}/edit"
    assert_includes last_response.body, "作成日時: 2001-02-03 04:05:06"
    assert_includes last_response.body, "更新日時: 2002-03-04 05:06:07"
  end

  def test_index_dims_done_tasks
    { "DONE" => true, "NOT_YET" => false, "PENDING" => false }.each do |status, dimmed|
      create_task(name: "名前#{status}", status: status)
      get "/tasks", status: status
      name_class = last_response.body[/<td class="([^"]*)">名前#{status}</, 1]
      assert_equal dimmed, name_class.include?("text-gray-500"), status
    end
  end

  def test_index_shows_status_badges_in_different_colors
    colors = Todo::Web::App::STATUS_COLORS
    assert_equal Todo::Task.statuses.keys, colors.keys
    assert_equal colors.size, colors.values.uniq.size
    labels = { "NOT_YET" => "未着手", "DONE" => "完了", "PENDING" => "保留" }
    colors.each_key { |status| create_task(status: status) }
    get "/tasks"
    colors.each do |status, color|
      assert_match %r{<span class="[^"]*#{color}">#{labels.fetch(status)}</span>}, last_response.body
    end
  end

  def test_index_shows_done_button_only_for_unfinished_tasks
    %w[NOT_YET PENDING].each do |status|
      create_task(status: status)
      get "/tasks", status: status
      assert_match %r{<button type="submit"[^>]*>完了</button>}, last_response.body
      assert_includes last_response.body, '<input type="hidden" name="status" value="DONE">'
      assert_equal 2, last_response.body.scan("name=\"filter\" value=\"#{status}\"").size
    end
    create_task(status: "DONE")
    get "/tasks", status: "DONE"
    refute_includes last_response.body, "完了</button>"
  end

  def test_done_button_request_changes_only_status
    task = create_task
    post "/tasks/#{task.id}", _method: "PUT", status: "DONE", filter: "NOT_YET"
    assert_equal "/tasks?status=NOT_YET", location
    task.reload
    assert_equal ["買い物", "牛乳を買う", "DONE"], [task.name, task.content, task.status]
  end

  def test_form_shows_required_labels_and_length_hint
    task = create_task
    ["/tasks/new", "/tasks/#{task.id}/edit"].each do |path|
      get path
      body = last_response.body
      { "name" => "タスク名", "content" => "内容" }.each do |id, label|
        assert_match %r{<label for="#{id}"[^>]*>#{label} <span[^>]*>必須</span></label>}, body
        assert_match(/<(input|textarea) id="#{id}"[^>]* aria-required="true"/, body)
      end
      assert_match(/<input id="name"[^>]* maxlength="140"[^>]* aria-describedby="name-hint"/, body)
      assert_match(/<p id="name-hint"[^>]*>140文字以内で入力してください</, body)
    end
  end

  # 入力欄の開始タグ
  def field_tag(id)
    last_response.body[/<(?:input|textarea|select) id="#{id}"[^>]*>/]
  end

  def test_form_marks_only_invalid_fields
    post "/tasks", name: "掃除", content: ""
    assert_includes field_tag("content"), "border-red-500"
    assert_includes field_tag("content"), 'aria-invalid="true"'
    assert_includes field_tag("content"), 'aria-describedby="content-error"'
    assert_match(/<p id="content-error"[^>]*>内容を入力してください</, last_response.body)
    refute_includes field_tag("name"), "border-red-500"
    assert_includes field_tag("name"), 'aria-invalid="false"'
    refute_includes last_response.body, 'id="name-error"'
    # タイトルの下のまとめも残す
    assert_includes last_response.body, "<li>内容を入力してください</li>"
  end

  def test_edit_form_marks_invalid_fields
    task = create_task
    put "/tasks/#{task.id}", name: "あ" * 141, status: "UNKNOWN"
    assert_includes field_tag("name"), 'aria-describedby="name-hint name-error"'
    assert_match(/<p id="name-error"[^>]*>タスク名は140文字以内で入力してください</, last_response.body)
    assert_match(/<p id="status-error"[^>]*>ステータスは /, last_response.body)
    get "/tasks/#{task.id}/edit"
    refute_includes last_response.body, "-error"
    refute_includes last_response.body, "border-red-500"
  end

  def test_name_is_focused_only_on_create_form
    task = create_task
    get "/tasks/new"
    assert_match(/<input id="name"[^>]* autofocus /, last_response.body)
    assert_equal 1, last_response.body.scan("autofocus").size
    get "/tasks/#{task.id}/edit"
    refute_includes last_response.body, "autofocus"
  end

  def test_edit_form_shows_japanese_status_labels
    task = create_task(status: "PENDING")
    get "/tasks/#{task.id}/edit"
    options = last_response.body.scan(%r{<option value="(\w+)" (selected)?>([^<]+)</option>})
    assert_equal [["NOT_YET", nil, "未着手"], ["DONE", nil, "完了"], %w[PENDING selected 保留]], options
  end

  def test_first_invalid_field_is_focused
    task = create_task
    {
      { name: "", content: "" } => "name",
      { name: "掃除", content: "" } => "content",
      { name: "掃除", content: "部屋", status: "UNKNOWN" } => "status"
    }.each do |params, id|
      put "/tasks/#{task.id}", params
      assert_equal 422, last_response.status
      assert_includes field_tag(id), " autofocus "
      assert_equal 1, last_response.body.scan("autofocus").size
    end
    post "/tasks", name: "掃除", content: ""
    assert_includes field_tag("content"), " autofocus "
    assert_equal 1, last_response.body.scan("autofocus").size
  end

  def test_form_keeps_filter
    task = create_task
    ["/tasks/new", "/tasks/#{task.id}/edit"].each do |path|
      get path, filter: "PENDING"
      assert_includes last_response.body, '<input type="hidden" name="filter" value="PENDING">'
      assert_match %r{<a href="/tasks\?status=PENDING"[^>]*>一覧に戻る}, last_response.body
    end
  end

  def test_form_keeps_filter_after_errors
    task = create_task
    post "/tasks", name: "", content: "", filter: "DONE"
    assert_includes last_response.body, 'name="filter" value="DONE"'
    put "/tasks/#{task.id}", name: "", filter: "DONE"
    assert_includes last_response.body, 'name="filter" value="DONE"'
  end

  def test_redirects_keep_filter
    post "/tasks", name: "掃除", content: "部屋", filter: "NOT_YET"
    assert_equal "/tasks?status=NOT_YET", location
    task = Todo::Task.last
    put "/tasks/#{task.id}", status: "DONE", filter: "PENDING"
    assert_equal "/tasks?status=PENDING", location
    assert_equal "DONE", task.reload.status
    delete "/tasks/#{task.id}", filter: "DONE"
    assert_equal "/tasks?status=DONE", location
  end

  def test_index_searches_within_status
    ids = %w[NOT_YET DONE DONE].map { |status| create_task(name: "週次レポート", status: status).id }
    create_task(name: "掃除", status: "DONE")
    get "/tasks", q: "レポート"
    assert_equal ids.reverse, listed_ids
    get "/tasks", q: "　レポート ", status: "DONE"
    assert_equal ids.last(2).reverse, listed_ids
    assert_includes last_response.body, "「レポート」の検索結果: 2件"
    assert_match(/<input type="search" name="q" value="レポート"/, last_response.body)
    assert_includes last_response.body, '<input type="hidden" name="status" value="DONE">'
    assert_match %r{<a href="/tasks\?status=DONE"[^>]*>検索を解除}, last_response.body
  end

  def test_index_search_without_results
    create_task
    get "/tasks", q: "<b>なし</b>"
    assert_includes last_response.body, "条件に合うタスクはありません"
    refute_includes last_response.body, "<b>なし"
  end

  def test_blank_or_malformed_query_shows_all
    create_task
    ["q=", "q=%20%E3%80%80", "q[]=x", "q[a]=x"].each do |query|
      get "/tasks?#{query}"
      assert last_response.ok?, query
      assert_equal 1, listed_ids.size, query
      refute_includes last_response.body, "検索結果"
    end
  end

  def test_navigation_keeps_query
    get "/tasks", q: "a&b", status: "DONE"
    assert_includes last_response.body, 'href="/tasks?status=PENDING&amp;q=a%26b"'
    assert_match %r{<a href="/tasks\?q=a%26b"[^>]*>すべて}, last_response.body
  end

  def test_query_is_carried_through_operations
    task = create_task(name: "a&b")
    get "/tasks", q: "a&b", status: "NOT_YET"
    assert_includes last_response.body, 'href="/tasks/new?filter=NOT_YET&amp;q=a%26b"'
    # 完了と削除のフォーム
    assert_equal 2, last_response.body.scan('<input type="hidden" name="q" value="a&amp;b">').size

    get "/tasks/#{task.id}/edit", q: "a&b", filter: "NOT_YET"
    assert_includes last_response.body, '<input type="hidden" name="q" value="a&amp;b">'
    assert_match %r{<a href="/tasks\?status=NOT_YET&amp;q=a%26b"[^>]*>一覧に戻る}, last_response.body

    put "/tasks/#{task.id}", status: "DONE", q: "a&b", filter: "NOT_YET"
    assert_equal "/tasks?status=NOT_YET&q=a%26b", location
    delete "/tasks/#{task.id}", q: "a&b"
    assert_equal "/tasks?q=a%26b", location
    post "/tasks", name: "掃除", content: "部屋", q: "レポート"
    follow_redirect!
    assert_includes last_response.body, "「レポート」の検索結果"
  end

  # 名前が「名前1」から始まるタスクをまとめて作り、ID を作成順に返す
  def create_tasks(count, **attrs)
    Array.new(count) { |index| create_task(name: "名前#{index + 1}", **attrs).id }
  end

  def test_pager_is_hidden_for_single_page
    create_tasks(20)
    get "/tasks"
    assert_equal 20, listed_ids.size
    refute_includes last_response.body, "ページ切り替え"
  end

  def test_index_is_split_into_pages
    ids = create_tasks(45).reverse
    { 1 => ids[0, 20], 2 => ids[20, 20], 3 => ids[40, 5] }.each do |page, expected|
      get "/tasks", page: page
      assert_equal expected, listed_ids
      assert_includes last_response.body, "#{page} / 3ページ"
    end
    assert_includes last_response.body, "全45件中 41〜45件"
  end

  def test_pager_links_keep_conditions
    create_tasks(45, status: "DONE")
    get "/tasks", status: "DONE", q: "名前", page: 2
    links = last_response.body.scan(/<a href="([^"]*)" rel="(prev|next)"/)
    query = "status=DONE&amp;q=%E5%90%8D%E5%89%8D"
    assert_equal [["/tasks?#{query}", "prev"], ["/tasks?#{query}&amp;page=3", "next"]], links
    assert_includes last_response.body, "「名前」の検索結果: 45件"

    get "/tasks"
    assert_equal ["next"], last_response.body.scan(/ rel="(prev|next)"/).flatten
    get "/tasks", page: 3
    assert_equal ["prev"], last_response.body.scan(/ rel="(prev|next)"/).flatten
  end

  def test_changing_conditions_returns_to_first_page
    create_tasks(45)
    get "/tasks", q: "名前", page: 2
    nav_html = last_response.body[%r{<nav class=.*?</nav>}m]
    refute_includes nav_html, "page="
    assert_match %r{<a href="/tasks"[^>]*>検索を解除}, last_response.body
    refute_includes last_response.body[%r{<form[^>]*role="search".*?</form>}m], "page"
  end

  def test_out_of_range_or_invalid_page
    ids = create_tasks(21).reverse
    [4, "9" * 30].each do |page|
      get "/tasks", page: page
      assert_equal ids.last(1), listed_ids
      # 行の操作にも、実際に表示しているページを引き継ぐ
      assert_includes last_response.body, '<input type="hidden" name="page" value="2">'
    end
    ["page=0", "page=-1", "page=abc", "page=", "page[]=2"].each do |query|
      get "/tasks?#{query}"
      assert_equal ids.first(20), listed_ids, query
    end
    get "/tasks", q: "なし", page: 2
    assert_includes last_response.body, "条件に合うタスクはありません"
  end

  def test_operations_return_to_same_page_except_create
    ids = create_tasks(21)
    put "/tasks/#{ids[0]}", name: "更新", page: 2
    assert_equal "/tasks?page=2", location
    get "/tasks/new", page: 2
    assert_match %r{<a href="/tasks\?page=2"[^>]*>一覧に戻る}, last_response.body
    # 最後のページの最後の1件を削除したら、残っている最後のページを表示する
    delete "/tasks/#{ids[0]}", page: 2
    assert_equal "/tasks?page=2", location
    follow_redirect!
    assert_equal ids.drop(1).reverse, listed_ids
    # 新しいタスクは先頭に出るので、1ページ目に戻る
    post "/tasks", name: "掃除", content: "部屋", filter: "NOT_YET", page: 2
    assert_equal "/tasks?status=NOT_YET", location
  end

  def test_index_sorts_tasks
    ids = create_tasks(3)
    Todo::Task.find(ids[1]).update!(updated_at: 1.hour.from_now)
    {
      "newest" => ids.reverse, "oldest" => ids, "updated" => [ids[1], ids[2], ids[0]]
    }.each do |sort, expected|
      get "/tasks", sort: sort
      assert_equal expected, listed_ids, sort
      assert_equal [sort], last_response.body.scan(/<option value="(\w+)" selected>/).flatten
    end
    ["sort=UNKNOWN", "sort=", "sort[]=oldest"].each do |query|
      get "/tasks?#{query}"
      assert_equal ids.reverse, listed_ids, query
    end
  end

  def test_sort_works_with_other_conditions
    ids = create_tasks(21, status: "DONE")
    create_task(name: "名前", status: "NOT_YET")
    get "/tasks", status: "DONE", q: "名前", sort: "oldest", page: 2
    assert_equal ids.last(1), listed_ids
    assert_includes last_response.body, '<a href="/tasks?status=DONE&amp;q=%E5%90%8D%E5%89%8D&amp;sort=oldest" rel="prev"'
    assert_match %r{<a href="/tasks\?status=DONE&amp;sort=oldest"[^>]*>検索を解除}, last_response.body
    assert_includes last_response.body, 'href="/tasks?status=PENDING&amp;q=%E5%90%8D%E5%89%8D&amp;sort=oldest"'
    # 完了済みなので、行のフォームは削除だけ
    assert_equal 1, last_response.body.scan('<input type="hidden" name="sort" value="oldest">').size
  end

  def test_sort_is_carried_through_operations
    task = create_task
    get "/tasks/#{task.id}/edit", sort: "updated"
    assert_includes last_response.body, '<input type="hidden" name="sort" value="updated">'
    put "/tasks/#{task.id}", name: "更新", sort: "updated", page: 2
    assert_equal "/tasks?sort=updated&page=2", location
    post "/tasks", name: "掃除", content: "部屋", sort: "oldest", page: 2
    assert_equal "/tasks?sort=oldest", location
    delete "/tasks/#{task.id}", sort: "newest"
    assert_equal "/tasks", location
  end

  def test_invalid_filter_is_ignored
    post "/tasks", name: "掃除", content: "部屋", filter: "//example.com"
    assert_equal "/tasks", location
  end

  def test_success_messages_are_shown_once
    post "/tasks", name: "掃除", content: "部屋"
    assert_notice "タスク「掃除」を作成しました"
    task = Todo::Task.last
    put "/tasks/#{task.id}", name: "洗濯"
    assert_notice "タスク「洗濯」を更新しました"
    delete "/tasks/#{task.id}"
    assert_notice "タスク「洗濯」を削除しました"
  end

  # リダイレクト先にメッセージが出て、再読み込みすると消えることを確かめる
  def assert_notice(message)
    follow_redirect!
    assert_match(/<p role="status"[^>]*>#{message}</, last_response.body)
    get "/tasks"
    refute_includes last_response.body, 'role="status"'
  end

  def test_success_message_is_shown_on_any_next_page
    { "/tasks/new" => 200, "/tasks/0/edit" => 404 }.each do |path, status|
      post "/tasks", name: "掃除", content: "部屋"
      get path
      assert_equal status, last_response.status
      assert_match(/<p role="status"[^>]*>タスク「掃除」を作成しました</, last_response.body)
      get "/tasks"
      refute_includes last_response.body, 'role="status"'
    end
  end

  def test_success_message_survives_redirect
    post "/tasks", name: "掃除", content: "部屋"
    get "/"
    assert_notice "タスク「掃除」を作成しました"
  end

  def test_alert_message
    get "/tasks", {}, "rack.session" => { "flash" => { "alert" => "<b>注意</b>" } }
    assert_match(/<p role="alert" class="[^"]*bg-red-50[^"]*">&lt;b&gt;注意/, last_response.body)
    refute_includes last_response.body, 'role="status"'
  end

  def test_success_message_escapes_html
    post "/tasks", name: "<script>alert(1)</script>", content: "内容"
    follow_redirect!
    assert_includes last_response.body, 'role="status"'
    refute_includes last_response.body, "<script>alert(1)"
  end

  def test_no_success_message_after_errors
    post "/tasks", name: "", content: ""
    get "/tasks"
    refute_includes last_response.body, 'role="status"'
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
