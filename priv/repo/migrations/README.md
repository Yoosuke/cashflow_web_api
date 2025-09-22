# Migrations

このディレクトリにはデータベースのマイグレーションファイルが格納されます。

## マイグレーションの作成方法

```bash
# テーブルを作成する場合
mix ecto.gen.migration create_projects

# 既存テーブルを変更する場合
mix ecto.gen.migration add_status_to_projects
```

## マイグレーションの実行

```bash
# マイグレーションを実行
mix ecto.migrate

# ロールバック（最後のマイグレーションを取り消し）
mix ecto.rollback

# 特定のバージョンまでロールバック
mix ecto.rollback --to 20250922000000
```
