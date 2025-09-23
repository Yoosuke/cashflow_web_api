# Issue #6 引き継ぎ情報: Projects Context 実装準備

## 📊 現在の実装状況

### ✅ 完了済み (Issue #1-5)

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

#### 4. Projectsスキーマ (Issue #5) ✅ NEW!
```elixir
# 利用可能なProjectドメインモジュール
- Projects.Project  # スキーマ定義
  - changeset/2
  - status_changeset/2
  - risk_adjusted_revenue/1
  - total_expected_revenue/1
  - active/1 (query helper)
  - recent/1 (query helper)
```

---

## 🎯 Issue #6 実装内容

### 担当領域: Projects
### 前提: Issue #5 完了 ✅
### 作業内容:
- [ ] `Projects` コンテキスト（公開API）
- [ ] `list_projects/1`（フィルタ、ソート、ページング）
- [ ] `get_project/1`, `create_project/1`, `update_project/2`, `delete_project/1`
- [ ] `ProjectQuery` モジュール（読取最適化）
- [ ] ユニットテスト
### 見積時間: 3時間

---

## 📁 作成予定ファイル

```
/Users/dev/Desktop/cash_flow_api/
├── lib/cash_flow_api/
│   └── projects/
│       ├── project.ex          # ✅ Issue #5で作成済み
│       ├── projects.ex         # ← Issue #6で作成（Context）
│       └── project_query.ex    # ← Issue #6で作成（Query）
└── test/cash_flow_api/
    └── projects/
        ├── project_test.exs     # ✅ Issue #5で作成済み
        └── projects_test.exs    # ← Issue #6で作成
```

---

## 🔧 実装仕様

### 1. Projects Context (`projects.ex`)

#### 基本構造
```elixir
defmodule CashFlowApi.Projects do
  @moduledoc """
  Projects context - プロジェクト管理の公開API
  """
  
  import Ecto.Query
  alias CashFlowApi.Repo
  alias CashFlowApi.Projects.{Project, ProjectQuery}
  alias CashFlowApi.Core.{Pagination, Filtering, Sort}
  
  # Public API functions
end
```

#### 実装する関数

##### `list_projects/1`
```elixir
@spec list_projects(keyword()) :: {:ok, map()} | {:error, term()}
def list_projects(opts \\ [])
```
- **入力**: `[filters: map(), sort: list(), page: tuple()]`
- **処理**:
  1. ProjectQuery.base_query/0
  2. フィルタ適用（status, client, date範囲, etc）
  3. ソート適用
  4. ページネーション適用
- **出力**: `{:ok, %{data: [Project.t()], meta: pagination_meta}}`

##### `get_project/1`
```elixir
@spec get_project(binary()) :: {:ok, Project.t()} | {:error, :not_found}
def get_project(id)
```

##### `create_project/1`
```elixir
@spec create_project(map()) :: {:ok, Project.t()} | {:error, Ecto.Changeset.t()}
def create_project(attrs)
```
- changesetを通してバリデーション
- Repo.insert

##### `update_project/2`
```elixir
@spec update_project(Project.t() | binary(), map()) :: 
  {:ok, Project.t()} | {:error, Ecto.Changeset.t() | :not_found}
def update_project(project_or_id, attrs)
```

##### `delete_project/1`
```elixir
@spec delete_project(Project.t() | binary()) :: 
  {:ok, Project.t()} | {:error, Ecto.Changeset.t() | :not_found}
def delete_project(project_or_id)
```

##### ビジネスロジック関数
```elixir
@spec update_project_status/2
@spec calculate_monthly_revenue/1  # 月次収益集計
@spec get_active_projects_revenue/0  # アクティブプロジェクト収益合計
@spec get_projects_by_risk_level/1
```

### 2. ProjectQuery モジュール (`project_query.ex`)

#### 基本構造
```elixir
defmodule CashFlowApi.Projects.ProjectQuery do
  @moduledoc """
  プロジェクトクエリの最適化モジュール
  """
  
  import Ecto.Query
  alias CashFlowApi.Projects.Project
  
  @doc "基本クエリ（共通のプリロードやデフォルト条件）"
  def base_query do
    from(p in Project)
  end
  
  @doc "フィルタ適用"
  def filter(query, filters)
  
  @doc "ソート適用"
  def sort(query, sort_params)
  
  @doc "検索（名前/クライアント）"
  def search(query, search_term)
end
```

#### フィルタ実装パターン
```elixir
def filter(query, filters) do
  query
  |> filter_by_status(filters["status"])
  |> filter_by_client(filters["client"])
  |> filter_by_date_range(filters["start_date_from"], filters["start_date_to"])
  |> filter_by_risk_level(filters["risk_level"])
  |> filter_by_probability_range(filters["probability_min"], filters["probability_max"])
end

defp filter_by_status(query, nil), do: query
defp filter_by_status(query, status) when is_binary(status) do
  from p in query, where: p.status == ^status
end
defp filter_by_status(query, statuses) when is_list(statuses) do
  from p in query, where: p.status in ^statuses
end
```

---

## 🧪 テスト戦略

### 1. Context テスト (`projects_test.exs`)

```elixir
defmodule CashFlowApi.ProjectsTest do
  use CashFlowApi.DataCase
  
  alias CashFlowApi.Projects
  
  describe "list_projects/1" do
    test "基本的なリスト取得"
    test "status フィルタ"
    test "日付範囲フィルタ"
    test "ソート（昇順/降順）"
    test "ページネーション"
    test "複合条件"
  end
  
  describe "get_project/1" do
    test "存在するプロジェクト"
    test "存在しないプロジェクト"
    test "無効なID形式"
  end
  
  describe "create_project/1" do
    test "有効なデータ"
    test "無効なデータ"
    test "境界値"
  end
  
  describe "update_project/2" do
    test "有効な更新"
    test "無効な更新"
    test "存在しないプロジェクト"
  end
  
  describe "delete_project/1" do
    test "削除成功"
    test "存在しないプロジェクト"
  end
  
  describe "ビジネスロジック" do
    test "月次収益計算"
    test "リスク調整収益"
    test "アクティブプロジェクト集計"
  end
end
```

---

## 📋 実装チェックリスト

### 必須実装
- [ ] Projects Context (`projects.ex`)
  - [ ] list_projects/1
  - [ ] get_project/1
  - [ ] create_project/1
  - [ ] update_project/2
  - [ ] delete_project/1

- [ ] ProjectQuery (`project_query.ex`)
  - [ ] base_query/0
  - [ ] filter/2
  - [ ] sort/2
  - [ ] search/2
  - [ ] 各種filter_by_* 関数

- [ ] テスト (`projects_test.exs`)
  - [ ] CRUD操作テスト
  - [ ] フィルタリングテスト
  - [ ] ソートテスト
  - [ ] ページネーションテスト
  - [ ] エラーケーステスト

### オプション（余力があれば）
- [ ] バルク操作（bulk_update_status/2）
- [ ] 統計関数（get_project_statistics/0）
- [ ] キャッシュ層（ETS使用）

---

## 💡 実装のポイント

### 1. パイプ演算子の活用
```elixir
def list_projects(opts) do
  base_query()
  |> filter(opts[:filters])
  |> sort(opts[:sort])
  |> paginate(opts[:page])
  |> Repo.all()
  |> format_response()
end
```

### 2. with文でのエラーハンドリング
```elixir
def update_project(id, attrs) do
  with {:ok, project} <- get_project(id),
       {:ok, updated} <- project |> Project.changeset(attrs) |> Repo.update() do
    {:ok, updated}
  else
    {:error, :not_found} -> {:error, :not_found}
    {:error, changeset} -> {:error, changeset}
  end
end
```

### 3. 純粋関数の分離
```elixir
# 純粋関数（副作用なし）
def calculate_risk_adjusted_revenue(projects) do
  projects
  |> Enum.map(&Project.risk_adjusted_revenue/1)
  |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
end

# 副作用あり（DB access）
def get_total_revenue do
  list_active_projects()
  |> calculate_risk_adjusted_revenue()
end
```

### 4. フィルタの動的構築
```elixir
defp build_filters(params) do
  %{}
  |> maybe_add_filter("status", params["filter"]["status"])
  |> maybe_add_filter("client", params["filter"]["client"])
  |> maybe_add_date_range(params["filter"])
end

defp maybe_add_filter(filters, _key, nil), do: filters
defp maybe_add_filter(filters, key, value), do: Map.put(filters, key, value)
```

---

## 🔗 利用する共通モジュール

### Core.Filtering
```elixir
# 使用例
filters = Filtering.parse(params)
query |> ProjectQuery.filter(filters)
```

### Core.Sort
```elixir
# 使用例
sort_params = Sort.parse(params, default: "-updated_at")
query |> ProjectQuery.sort(sort_params)
```

### Core.Pagination
```elixir
# 使用例
{page, size, cursor} = Pagination.parse(params)
query |> Pagination.paginate(page: page, size: size, cursor: cursor)
```

---

## ⚠️ 注意事項

1. **N+1問題**: 必要に応じてpreloadを使用
2. **UUID検証**: 無効なUUID形式のエラーハンドリング
3. **トランザクション**: 複数更新時はRepo.transaction使用
4. **並行性**: 楽観的ロックの検討（version field）
5. **キャッシュ**: 頻繁にアクセスされるデータのETS検討

---

## 🚀 開発開始コマンド

```bash
# 作業ディレクトリ
cd /Users/dev/Desktop/cash_flow_api

# ブランチ作成
git checkout -b feature/issue6-projects-context

# ファイル作成
touch lib/cash_flow_api/projects/projects.ex
touch lib/cash_flow_api/projects/project_query.ex
touch test/cash_flow_api/projects/projects_test.exs

# 開発サーバー起動
iex -S mix phx.server

# テスト実行（ウォッチモード）
mix test.watch test/cash_flow_api/projects/
```

---

## 📝 コーディングルール遵守事項

1. **スキーマ先行**: OpenAPIの仕様に従う
2. **純粋関数**: ビジネスロジックは副作用なし
3. **DRY原則**: 共通処理は抽出
4. **小さく作る**: 1関数1責任
5. **型定義**: @spec/@type を必ず記載
6. **ドキュメント**: @moduledoc/@doc 必須
7. **エラーハンドリング**: `{:ok, _} | {:error, _}` パターン統一

---

## 📊 期待される成果物

### 完了条件
- [ ] 全CRUD操作が動作
- [ ] フィルタ/ソート/ページネーション統合
- [ ] テストカバレッジ 85%以上
- [ ] mix format 実行済み
- [ ] credo 警告なし
- [ ] dialyzer 通過

### 成功指標
- APIレスポンス p95 < 200ms（50件ページング）
- 複雑なフィルタ条件でも正常動作
- エラーメッセージが明確

---

## 📚 参考資料

### 既存実装
- OpenAPI仕様: `/priv/openapi/openapi.yml`
- コントローラスタブ: `/lib/cash_flow_api_web/controllers/project_controller.ex`
- 共通モジュール: `/lib/cash_flow_api/core/`

### Elixir/Phoenix ドキュメント
- [Ecto.Query](https://hexdocs.pm/ecto/Ecto.Query.html)
- [Phoenix Context](https://hexdocs.pm/phoenix/contexts.html)
- [Ecto.Changeset](https://hexdocs.pm/ecto/Ecto.Changeset.html)

---

これでIssue #6の実装を開始できます！
ProjectスキーマとCoreモジュールを活用して、効率的な実装が可能です。
