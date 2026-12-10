# todo

Ruby 製の Todo 管理 CLI ツールです。タスクの作成・一覧・更新・削除ができます。

- Ruby 4.0.x
- [Thor](https://github.com/rails/thor)（コマンドライン引数）
- Active Record + SQLite3（データベース）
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
```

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
exe/todo              # 実行ファイル
lib/todo/
  cli.rb              # コマンドの定義（Thor）
  database.rb         # データベース接続とテーブル作成
  locale.rb           # 翻訳ファイルの読み込み
  logger.rb           # 出力用の Logger
  task.rb             # Task モデル
test/                 # テスト（minitest）
```
