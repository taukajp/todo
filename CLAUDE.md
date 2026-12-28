# ToDo管理ツール

RubyによるTodo管理アプリケーション

## 技術構成

- Ruby 4.0.x
- RubyGemsで実装
- DB：SQLite3
- テストツール：minitest
- Webフレームワーク：Sinatra（詳細は「Webアプリケーション」を参照）
- `irb` を Gemfile に追加（Ruby 4.0 では標準で入らず、YARD が警告を出すため）

## 実装方針

- CLIアプリケーション、及び、Webアプリケーションで実装
- コマンドライン引数は `Thor` gemを使う
- Todoタスクの作成、Todoタスクの一覧、Todoタスクの更新、Todoタスクの削除、Todoタスクのヘルプ、Webアプリケーションの起動を実装
- 以下のコマンドで実装
  - Todoタスクの作成
    - `todo create -n[--name] <タスク名> -c[--content] <内容>`
      - デフォルトで<ステータス:NOT_YET>
  - Todoタスクの一覧
    - `todo list -s[--status] <ステータス:(NOT_YET|DONE|PENDING)>`
      - 省略したら全件表示
      - ID・ステータス・タスク名・内容・更新日時を、列をそろえた表で表示。端末に出力するときだけ、幅に合わせて長いタスク名と内容を省略する
  - Todoタスクの更新
    - `todo update <id> -n[--name] <タスク名> -c[--content] <内容> -s[--status] <ステータス:(NOT_YET|DONE|PENDING)>`
      - `id` だけは必須。更新する項目を1つも指定しなかったときは何もしない
  - Todoタスクの削除
    - `todo delete <id>`
  - Todoタスクのヘルプ
    - `todo -h[--help]`
  - Webアプリケーションの起動
    - `todo server -p[--port] <ポート番号>`
      - 省略時のポート番号は 4567（Sinatra の初期値）
- データベース
  - `Active Record` gemを使う
  - tasksテーブル
    - id: integer
    - name: string
    - content: text
    - status: integer（NOT_YET: 0, DONE: 1, PENDING: 2）
    - created_at: datetime
    - updated_at: datetime
  - 設定値: config/database.yml
    - 開発: db/development.sqlite3
    - テスト: db/test.sqlite3
  - 開発用とテスト用の切り替え方法
    - 環境変数 TODO_ENV（初期値は development）で切り替え

## 入力チェック

- Active Record の validatesを使う
  - name: 必須。140文字以下
  - content: 必須
  - status: 必須（許可された値のみ）
- エラーメッセージは日本語で表示する（翻訳ファイル: config/locales/ja.yml）

## Webアプリケーション

- Webフレームワーク：Sinatra
- テンプレートエンジン：erb
- cssフレームワーク：Tailwind CSS（CDNで読み込み、ビルド環境は作らない）
- Webサーバー：Puma（rackup で起動）
- PCとスマホに対応したレスポンシブデザイン
- テスト：minitest + `rack-test`

### ルーティング

| 画面     | ルーティング        | パラメータ                 |
| -------- | ------------------- | -------------------------- |
| 一覧画面 | GET /tasks          | status, q, sort, page      |
| 作成画面 | GET /tasks/new      | なし                       |
| 作成     | POST /tasks         | name, content              |
| 編集画面 | GET /tasks/:id/edit | なし                       |
| 編集     | PUT /tasks/:id      | name, content, status      |
| 削除     | DELETE /tasks/:id   | なし                       |

- `GET /` は `/tasks` へリダイレクト
- 一覧の `status` は `NOT_YET|DONE|PENDING`。省略したとき、または不正な値のときは全件表示
- 一覧の `q` は検索する文字列。タスク名または内容の部分一致で、`status` と併用できる。空のときは検索しない
- 一覧は1ページ20件。`page` はページ番号で、省略したとき、または不正な値のときは1ページ目、最後のページを超えたときは最後のページを表示
  - 絞り込み・検索・並び順を変えたら1ページ目に戻る
- 一覧の `sort` は並び順。`newest`（新しい順: id の降順）、`oldest`（古い順: id の昇順）、`updated`（更新が新しい順）。省略したとき、または不正な値のときは `newest`
- 作成・編集・削除に成功したら、操作前の表示条件（絞り込み・検索・並び順・ページ）を保って一覧へリダイレクト（例: `/tasks?status=DONE&q=<検索語>`。条件なしなら `/tasks`）
  - 絞り込みは `filter` パラメータ（`NOT_YET|DONE|PENDING`）、検索は `q`、並び順は `sort`、ページは `page` パラメータで作成・編集・削除の各ルートに引き継ぐ。省略したとき、または不正な値のときは、その条件を初期値にした一覧へ戻る
  - 作成のときだけは、新しい順なら新しいタスクが見えるように、並び順に関わらず1ページ目へ戻る
- 作成・編集で入力エラーのときは、ステータスコード 422 で同じ画面を表示し直す
- 存在しない id を指定したときは 404 を返す
- HTMLフォームは GET / POST しか送れないため、PUT / DELETE は Sinatra の `method_override`（隠しフィールド `_method`）で送る

### 特記事項

- ナビゲーションに左から、`タイトル（Todo Application）`、`All Tasks`、`NOT YET Tasks`、`DONE Tasks`、`PENDING Tasks`を表示
- 一覧画面のタイトルの右端に、`新規作成ボタン`を表示
- タイトルの下に検索欄と並べ替えの選択欄を表示（並べ替えは選ぶとすぐに反映）。検索中は件数と`検索を解除`リンクも表示
- ナビゲーションでステータスを切り替えても、検索と並び順は保つ（`タイトル`のリンクは条件をすべて外す）
- 一覧が2ページ以上あるときは、一覧の下に`前へ`、ページ番号と件数、`次へ`を表示
- 一覧画面の各行の右端に、`完了ボタン`、`編集ボタン`、`削除ボタン`を配置
  - 塗りつぶしは`完了ボタン`だけにし、`編集ボタン`は枠線、`削除ボタン`は赤い文字だけにする
  - `完了ボタン`はステータスが `DONE` 以外の行だけに表示し、`PUT /tasks/:id` に `status=DONE` を送る
- 一覧画面の日時は更新日時だけを短く表示（今年なら `12/28 21:03`、それ以外は `2025/12/28`）。作成日時は編集画面の下に表示
- 一覧画面のタスク名は太字、内容は灰色で表示し、`DONE` のタスクはどちらも薄くする
- 一覧画面のステータスは、色分けしたバッジで表示（`NOT_YET`: 青、`DONE`: 緑、`PENDING`: 黄）
- 削除時にダイアログで警告メッセージを表示
- 作成画面と編集画面のタイトルの下に、エラーメッセージを表示
  - エラーがある入力欄は枠を赤くし、その欄のすぐ下にも同じメッセージを表示
- 作成画面と編集画面のフォームは、PCでは横幅を広げすぎない（最大 672px）
- 作成画面と編集画面の`タスク名`と`内容`に「必須」、`タスク名`の下に文字数の上限を表示
- 作成画面を開いたら、`タスク名`に自動でフォーカスする
- 作成・編集・削除に成功したら、次に表示する画面のタイトルの上に成功メッセージを1回だけ表示
  - Rails の Flash に似た `flash`（`lib/todo/web/flash.rb`）を使い、セッションで受け渡す。表示は共通レイアウトで行う
  - 種類は `flash[:notice]`（お知らせ: 緑）と `flash[:alert]`（警告: 赤）。入力エラーには使わない
- 起動は `todo server`（「実装方針」のコマンド一覧を参照）

## コーディング規約

- インデント幅は空白2文字
- `YARD` gemでドキュメントを生成

## 禁止事項

- `p`や`puts`は使わない。`Logger`で出力（メッセージだけ出す）

## 確認方法

- `bundle install && bundle exec rake test` が全部通る

## Git

- 最初のコミットは`--allow-empty`で空コミットにする
- mainブランチへの直接push禁止
