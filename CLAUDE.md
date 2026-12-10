# ToDo管理ツール

RubyによるTodo管理アプリケーション

## 技術構成

- Ruby 4.0.x
- RubyGemsで実装
- DB：SQLite3
- テストツール：minitest

## 実装方針

- CLIで実装
- コマンドライン引数は `Thor` gemを使う
- Todoタスクの作成、Todoタスクの一覧、Todoタスクの更新、Todoタスクの削除、Todoタスクのヘルプを実装
- 以下のコマンドで実装
  - Todoタスクの作成
    - `todo create -n[--name] <タスク名> -c[--content] <内容>`
      - デフォルトで<ステータス:NOT_YET>
  - Todoタスクの一覧
    - `todo list -s[--status] <ステータス:(NOT_YET|DONE|PENDING)>`
      - 省略したら全件表示
  - Todoタスクの更新
    - `todo update <id> -n[--name] <タスク名> -c[--content] <内容> -s[--status] <ステータス:(NOT_YET|DONE|PENDING)>`
      - `id` だけは必須。更新する項目を1つも指定しなかったときは何もしない
  - Todoタスクの削除
    - `todo delete <id>`
  - Todoタスクのヘルプ
    - `todo -h[--help]`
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
