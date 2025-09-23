# Issue #5 引き継ぎ情報: Projects ドメイン - スキーマ & Migration

## 📊 現在の実装状況

### ✅ 完了済み (Issue #1-4)

#### 1. 基盤構築 (Issue #1-2)
- ✅ Phoenix APIサーバー稼働中 (`http://localhost:4000`)
- ✅ Docker環境（PostgreSQL: 5432, Redis: 6379）
- ✅ OpenAPI仕様書 (`/priv/openapi/openapi.yml`)
- ✅ コントローラースタブ実装済み

#### 2. 共通モジュール (Issue #3)
```elixir
# 利用可能な共通モジュール
- Core.Repo         # データベースアクセス基盤
- Core.Filtering    # フィルタリング（filter[status]=active）
- Core.Sort         # ソート（sort=-created_at,name）
- Core.Pagination   # ページネーション（Cursor/Offset両対応）
- Core.Money        # 金額処理（Decimal精度保持）
```

#### 3. 認証基盤 (Issue #4)
```elixir
# 利用可能な認証モジュール
- Auth.Policy       # RBAC（owner/admin/analyst/viewer）
- Auth.Token        # JWT生成・検証
- Plugs.Auth        # 認証ミドルウェア
- Plugs.RequireRole # 役割要求プラグ
```

---

## 🎯 Issue #5 実装内容

### 担当領域: Projects
### 前提: Issue #1-3 完了 ✅
### 作業内容:
- [ ] `projects` テーブルのマイグレーション作成
- [ ] `Project` スキーマ定義（Ecto.Schema）
- [ ] Changeset & バリデーション
- [ ] インデックス設計（status, contract_type, start_date, gin_trgm）
- [ ] Seeds作成
### 見積時間: 2時間

---

## 📁 ディレクトリ構造

```
/Users/dev/Desktop/cash_flow_api/
├── lib/
│   ├── cash_flow_api/
│   │   ├── core/           # ✅ 実装済み
│   │   │   ├── repo.ex
│   │   │   ├── filtering.ex
│   │   │   ├── sort.ex
│   │   │   ├── pagination.ex
│   │   │   └── money.ex
│   │   ├── auth/           # ✅ 実装済み
│   │   │   ├── policy.ex
│   │   │   └── token.ex
│   │   ├── projects/       # ← Issue #5で作成
│   │   │   ├── project.ex  # スキーマ定義
│   │   │   └── (projects.ex は Issue #6で作成)
│   │   └── application.ex
│   └── cash_flow_api_web/
│       ├── controllers/
│       │   └── project_controller.ex  # ✅ スタブ実装済み
│       └── schemas/
│           └── project_schemas.ex     # ✅ OpenAPIスキーマ定義済み
├── priv/
│   ├── repo/
│   │   ├── migrations/     # ← マイグレーションファイル作成
│   │   └── seeds.exs       # ← Seeds追加
│   └── openapi/
│       └── openapi.yml     # ✅ API仕様定義済み
└── test/
    └── cash_flow_api/
        └── projects/       # ← テスト作成
```

---

## 📋 Projects テーブル仕様（要件定義書より）

### テーブル: `projects`

| カラム名 | 型 | 制約 | 説明 |
|---------|-----|------|------|
| id | UUID v7 | PK | 主キー |
| name | string | required | プロジェクト名 |
| client | string | - | クライアント名 |
| status | enum | default: pending | active/pending/completed/paused |
| contract_type | enum | - | fixed/monthly/hourly/commission |
| monthly_revenue | decimal | >= 0 | 月次収益 |
| expected_duration | integer | >= 0 | 予定期間（月） |
| start_date | date | required | 開始日 |
| end_date | date | nullable | 終了日 |
| description | text | - | 説明 |
| risk_level | enum | default: medium | low/medium/high |
| probability | integer | 0-100, default: 100 | 実現確率 |
| inserted_at | timestamp | - | 作成日時 |
| updated_at | timestamp | - | 更新日時 |

### インデックス
- `(status)` - ステータスでの検索高速化
- `(contract_type)` - 契約タイプでの検索
- `(start_date)` - 日付範囲検索
- `gin_trgm(name)` - プロジェクト名の部分一致検索

---

## 🔧 実装の手順

### 1. マイグレーション作成
```bash
cd /Users/dev/Desktop/cash_flow_api
mix ecto.gen.migration create_projects_table
```

### 2. マイグレーションファイル実装
```elixir
# priv/repo/migrations/xxx_create_projects_table.exs
defmodule CashFlowApi.Repo.Migrations.CreateProjectsTable do
  use Ecto.Migration

  def change do
    # Enum型の作成
    execute "CREATE TYPE project_status AS ENUM ('active', 'pending', 'completed', 'paused')"
    execute "CREATE TYPE contract_type AS ENUM ('fixed', 'monthly', 'hourly', 'commission')"
    execute "CREATE TYPE risk_level AS ENUM ('low', 'medium', 'high')"
    
    create table(:projects, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      # ... カラム定義
      timestamps()
    end
    
    # インデックス作成
    create index(:projects, [:status])
    # ...
  end
end
```

### 3. スキーマ定義
```elixir
# lib/cash_flow_api/projects/project.ex
defmodule CashFlowApi.Projects.Project do
  use Ecto.Schema
  import Ecto.Changeset
  
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  
  schema "projects" do
    field :name, :string
    field :status, Ecto.Enum, values: [:active, :pending, :completed, :paused]
    # ...
    timestamps()
  end
  
  def changeset(project, attrs) do
    project
    |> cast(attrs, [:name, :client, ...])
    |> validate_required([:name, :start_date])
    |> validate_number(:monthly_revenue, greater_than_or_equal_to: 0)
    # ...
  end
end
```

### 4. Seeds作成
```elixir
# priv/repo/seeds.exs に追加
alias CashFlowApi.Projects.Project
alias CashFlowApi.Repo

# 開発用プロジェクトデータ
projects = [
  %{
    name: "ECサイトリニューアル",
    client: "株式会社ABC",
    status: :active,
    contract_type: :monthly,
    monthly_revenue: Decimal.new("1200000"),
    expected_duration: 6,
    start_date: ~D[2025-01-01],
    risk_level: :medium,
    probability: 80
  },
  # ...
]

Enum.each(projects, fn attrs ->
  %Project{}
  |> Project.changeset(attrs)
  |> Repo.insert!()
end)
```

---

## ✅ Issue #5 受け入れ条件

1. **マイグレーション**
   - [ ] `projects` テーブル作成
   - [ ] 全カラム定義（UUID主キー、Enum型）
   - [ ] インデックス作成
   - [ ] ロールバック可能

2. **スキーマ**
   - [ ] Ecto.Schema定義
   - [ ] Ecto.Enum使用
   - [ ] timestamps()

3. **バリデーション**
   - [ ] 必須フィールド: name, start_date
   - [ ] 数値範囲: monthly_revenue >= 0
   - [ ] 数値範囲: probability 0-100
   - [ ] 日付検証: end_date >= start_date

4. **Seeds**
   - [ ] 開発用データ5件以上
   - [ ] 各ステータス、契約タイプを網羅

5. **テスト**
   - [ ] changeset テスト
   - [ ] バリデーションテスト

---

## 🚀 実装開始コマンド

```bash
# 作業ディレクトリ
cd /Users/dev/Desktop/cash_flow_api

# ブランチ作成（推奨）
git checkout -b feature/issue5-projects-schema

# マイグレーション生成
mix ecto.gen.migration create_projects_table

# 実装後のテスト
mix ecto.migrate
mix test test/cash_flow_api/projects/

# ロールバック確認
mix ecto.rollback
mix ecto.migrate
```

---

## 📝 コーディングルール遵守事項

1. **スキーマ先行**: OpenAPIスキーマ（既に定義済み）に従う
2. **純粋関数**: changesetは副作用なし
3. **DRY原則**: 共通バリデーションは関数化
4. **ドキュメント**: @moduledoc, @doc を必ず記載
5. **型定義**: @type で型を明示

---

## 🔗 参考資料

### 既存実装の参照先
- OpenAPI定義: `/priv/openapi/openapi.yml` の Project 関連
- コントローラスタブ: `/lib/cash_flow_api_web/controllers/project_controller.ex`
- スキーマ定義: `/lib/cash_flow_api_web/schemas/project_schemas.ex`

### 要件定義書
- Projects セクション: P.4 「4.1 Projects（プロジェクト）」
- 計算仕様: P.6 「9.1 CashFlow Summary」での月次収益計算

### コーディングルール
- 関数型設計の原則
- エラーハンドリング: `{:ok, value} | {:error, reason}`
- テストカバレッジ: 85%以上

---

## 📊 依存関係

### Issue #6 (Projects Context) が待っている
Issue #5完了後、すぐにIssue #6で以下を実装:
- `Projects` コンテキスト（公開API）
- `list_projects/1`（フィルタ、ソート、ページング）
- CRUD操作
- `ProjectQuery` モジュール

### 利用される共通モジュール
```elixir
# Issue #6 で利用予定
Core.Filtering  # filter[status]=active
Core.Sort       # sort=-created_at
Core.Pagination # page[cursor]=xxx
Core.Money      # monthly_revenue の処理
```

---

## ⚠️ 注意事項

1. **UUID v7**: PostgreSQL 13+ の `gen_random_uuid()` を使用
2. **Decimal精度**: monthly_revenue は `precision: 18, scale: 4`
3. **タイムゾーン**: 日時は UTC で保存、表示時に Asia/Tokyo 変換
4. **Enum型**: PostgreSQL のネイティブ ENUM 使用
5. **gin_trgm**: 拡張機能の有効化が必要（`CREATE EXTENSION IF NOT EXISTS pg_trgm`）

---

## 🎯 成功基準

Issue #5完了時点で:
1. `mix ecto.migrate` が成功
2. `mix ecto.rollback && mix ecto.migrate` が成功
3. `mix run priv/repo/seeds.exs` でテストデータ投入成功
4. `Project.changeset/2` が正しくバリデーション
5. 基本的なテストがパス

---

これでIssue #5の実装を開始できます！
共通モジュール（Core）と認証基盤（Auth）が完成しているため、
Issue #6以降でこれらを活用した効率的な実装が可能です。

実装者への申し送り:
- Coreモジュールは全て純粋関数で実装済み
- パイプ演算子での連結を前提とした設計
- エラーハンドリングは `{:ok, _} | {:error, _}` で統一
- テストヘルパー（DataCase）設定済み
