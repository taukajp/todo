# todo

Ruby 製の Todo 管理ツールです。CLI と Web 画面の両方から、タスクの作成・一覧・更新・削除ができます。

- Ruby 4.0.x
- [Thor](https://github.com/rails/thor)（コマンドライン引数）
- Active Record + SQLite3（データベース）
- Sinatra + erb + Tailwind CSS（Web 画面、サーバーは Puma）
- minitest（テスト）
- YARD（ドキュメント）

## セットアップ

```sh
bundle install
```

データベースファイルとテーブルは、初回実行時に自動で作成されます。

## 使い方

```sh
bundle exec exe/todo <コマンド> [オプション]
```

### タスクの作成

```sh
todo create -n <タスク名> -c <内容>
todo create --name <タスク名> --content <内容>
```

ステータスは `NOT_YET` で作成されます。

### タスクの一覧

```sh
todo list                  # 全件表示
todo list -s DONE          # ステータスで絞り込み
todo list --status PENDING
```

```console
$ todo list
ID  ステータス  タスク名      内容     更新日時
 1  DONE        買い物        牛乳 卵  2026-12-10 21:35
 2  NOT_YET     週次レポート  先週分   2026-12-11 09:00
```

内容の改行は空白に置き換えます。端末では、幅に合わせて長いタスク名と内容を「…」で省略します。全文を見たいときは `todo list | less` のようにパイプへ渡してください（省略しません）。

### タスクの更新

```sh
todo update <id> -n <タスク名> -c <内容> -s <ステータス>
todo update 1 -s DONE      # 指定した項目だけ更新
```

`id` 以外は省略できます。更新する項目を1つも指定しなかったときは何もしません。

### タスクの削除

```sh
todo delete <id>
```

### ヘルプ

```sh
todo -h
todo --help
todo help <コマンド>       # コマンドごとのヘルプ
todo <コマンド> -h         # 同上（--help も可）
```

### Web アプリケーションの起動

```sh
todo server                # http://localhost:4567/tasks で起動
todo server -p 8080        # ポート番号を指定
```

`Ctrl-C` で停止します。`bundle exec rackup` でも起動できます（`config.ru`）。

### 実行例

```console
$ todo create -n 買い物 -c 牛乳を買う
作成しました: [1] 買い物 (NOT_YET) 牛乳を買う 作成: 2026-12-10 21:34:46 更新: 2026-12-10 21:34:46
$ todo update 1 -s DONE
更新しました: [1] 買い物 (DONE) 牛乳を買う 作成: 2026-12-10 21:34:46 更新: 2026-12-10 21:35:02
$ todo create -n "" -c ""
エラー: タスク名を入力してください
エラー: 内容を入力してください
```

エラーのときは終了コード `1` で終了します。

## Web アプリケーション

| 画面 | ルーティング | パラメータ |
| --- | --- | --- |
| 一覧画面 | `GET /tasks` | `status`（省略・不正な値のときは全件）, `q`（検索する文字列）, `sort`（並び順: `newest` / `oldest` / `updated`）, `page`（ページ番号） |
| 作成画面 | `GET /tasks/new` | なし |
| 作成 | `POST /tasks` | `name`, `content` |
| 編集画面 | `GET /tasks/:id/edit` | なし |
| 編集 | `PUT /tasks/:id` | `name`, `content`, `status` |
| 削除 | `DELETE /tasks/:id` | なし |

- `GET /` は `/tasks` へリダイレクトします。
- 作成・編集・削除に成功すると一覧へ戻り、成功メッセージを1回だけ表示します（Rails の Flash に似た仕組みです）。ステータスの絞り込み・検索・並び順・ページは保ちます（`filter`・`q`・`sort`・`page` パラメータで引き継ぎます）。作成のときだけは1ページ目に戻ります。
- 画面上部のナビゲーションから、ステータスごとの一覧に切り替えられます。
- 一覧の検索欄で、タスク名と内容を部分一致で検索できます。ステータスの絞り込みと併用できます。英字の大文字と小文字は区別しませんが、全角と半角は区別します。
- 一覧は1ページ20件です。21件以上あるときは、一覧の下の「前へ」「次へ」で切り替えます。
- 一覧の並び順は、新しい順（初期値）・古い順・更新が新しい順から選べます（CLI の `todo list` は ID 順です）。
- 一覧には更新日時だけを短く表示します。作成日時は編集画面で確認できます。
- 一覧のステータスは日本語の名前で、色分けして表示します（未着手: 青、完了: 緑、保留: 黄）。URL のパラメータと CLI では `NOT_YET` / `DONE` / `PENDING` を使います。
- 一覧の「完了」ボタンで、タスクを `DONE` に変更できます（`DONE` のタスクには表示しません）。
- 削除の前に確認ダイアログが出ます。
- 作成画面・編集画面では、必須の項目とタスク名の文字数の上限を表示します。作成画面では、開いてすぐにタスク名を入力できます。
- 入力エラーは、作成画面・編集画面のタイトルの下と、該当する入力欄のすぐ下に日本語で表示されます。
- HTML フォームからの PUT / DELETE は、隠しフィールド `_method` で送ります。
- Tailwind CSS は CDN から読み込むため、画面の表示にはインターネット接続が必要です。

## ステータス

| ステータス | 値 | 意味 |
| --- | --- | --- |
| `NOT_YET` | 0 | 未着手（作成時の初期値） |
| `DONE` | 1 | 完了 |
| `PENDING` | 2 | 保留 |

## 入力チェック

| 項目 | ルール |
| --- | --- |
| タスク名 (`name`) | 必須、140文字以下 |
| 内容 (`content`) | 必須 |
| ステータス (`status`) | 必須、`NOT_YET` / `DONE` / `PENDING` のいずれか |

エラーメッセージは日本語で表示されます（`config/locales/ja.yml`）。

## 設定

データベースの接続先は `config/database.yml` で設定します。使用する環境は環境変数 `TODO_ENV` で切り替えます（初期値は `development`）。

| 環境 | データベースファイル |
| --- | --- |
| `development` | `db/development.sqlite3` |
| `test` | `db/test.sqlite3` |

パスはプロジェクトのフォルダを起点に解決するため、どのフォルダから実行しても同じデータベースを使います。

## 開発

```sh
bundle exec rake test   # テストを実行
bundle exec rake yard   # ドキュメントを doc/ に生成
```

## ディレクトリ構成

```
config/
  database.yml        # データベース設定
  locales/ja.yml      # 日本語の翻訳ファイル
db/                   # SQLite3 のデータベースファイル
config.ru             # rackup 用の設定
exe/todo              # 実行ファイル
lib/todo/
  cli.rb              # コマンドの定義（Thor）
  web/app.rb          # Web アプリケーション（Sinatra）
  web/views/          # 画面のテンプレート（erb）
  database.rb         # データベース接続とテーブル作成
  locale.rb           # 翻訳ファイルの読み込み
  logger.rb           # 出力用の Logger
  task.rb             # Task モデル
test/                 # テスト（minitest）
```
