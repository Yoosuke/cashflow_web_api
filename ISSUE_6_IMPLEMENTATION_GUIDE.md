# Issue #6 実装ガイド: Projects Context 詳細設計

## 🎯 実装方針

Issue #6では、Issue #5で作成したProjectスキーマを基に、ビジネスロジックとデータアクセス層を実装します。

## 📝 実装例とコードテンプレート

### 1. Projects Context (`lib/cash_flow_api/projects/projects.ex`)

```elixir
defmodule CashFlowApi.Projects do
  @moduledoc """
  Projects context - プロジェクト管理のビジネスロジック層
  
  このモジュールはProjectドメインの公開APIを提供し、
  外部からのデータアクセスを管理します。
  """
  
  import Ecto.Query, warn: false
  
  alias CashFlowApi.Repo
  alias CashFlowApi.Projects.{Project, ProjectQuery}
  alias CashFlowApi.Core.{Pagination, Filtering, Sort}
  
  # =====================================
  # Public API - CRUD Operations
  # =====================================
  
  @doc """
  プロジェクト一覧を取得
  
  ## Options
    - `:filters` - フィルタ条件のマップ
    - `:sort` - ソートパラメータのリスト
    - `:page` - ページネーションパラメータ
  
  ## Examples
  
      iex> list_projects(filters: %{"status" => "active"})
      {:ok, %{data: [%Project{}, ...], meta: %{...}}}
  """
  @spec list_projects(keyword()) :: {:ok, map()} | {:error, term()}
  def list_projects(opts \\ []) do
    filters = Keyword.get(opts, :filters, %{})
    sort = Keyword.get(opts, :sort, ["-updated_at"])
    page = Keyword.get(opts, :page, {1, 20, nil})
    
    query = 
      ProjectQuery.base_query()
      |> ProjectQuery.filter(filters)
      |> ProjectQuery.sort(sort)
    
    with {:ok, {projects, meta}} <- Pagination.paginate(query, page, Repo) do
      {:ok, %{data: projects, meta: meta}}
    end
  end
  
  @doc """
  IDでプロジェクトを取得
  """
  @spec get_project(binary()) :: {:ok, Project.t()} | {:error, :not_found}
  def get_project(id) do
    case Repo.get(Project, id) do
      nil -> {:error, :not_found}
      project -> {:ok, project}
    end
  end
  
  @doc """
  新規プロジェクトを作成
  """
  @spec create_project(map()) :: {:ok, Project.t()} | {:error, Ecto.Changeset.t()}
  def create_project(attrs \\ %{}) do
    %Project{}
    |> Project.changeset(attrs)
    |> Repo.insert()
  end
  
  @doc """
  プロジェクトを更新
  """
  @spec update_project(Project.t() | binary(), map()) :: 
    {:ok, Project.t()} | {:error, Ecto.Changeset.t() | :not_found}
  def update_project(%Project{} = project, attrs) do
    project
    |> Project.changeset(attrs)
    |> Repo.update()
  end
  
  def update_project(id, attrs) when is_binary(id) do
    with {:ok, project} <- get_project(id) do
      update_project(project, attrs)
    end
  end
  
  @doc """
  プロジェクトを削除
  """
  @spec delete_project(Project.t() | binary()) :: 
    {:ok, Project.t()} | {:error, Ecto.Changeset.t() | :not_found}
  def delete_project(%Project{} = project) do
    Repo.delete(project)
  end
  
  def delete_project(id) when is_binary(id) do
    with {:ok, project} <- get_project(id) do
      delete_project(project)
    end
  end
  
  # =====================================
  # Business Logic Functions
  # =====================================
  
  @doc """
  プロジェクトのステータスを更新
  """
  @spec update_project_status(binary(), atom()) :: 
    {:ok, Project.t()} | {:error, Ecto.Changeset.t() | :not_found}
  def update_project_status(project_id, new_status) do
    with {:ok, project} <- get_project(project_id) do
      project
      |> Project.status_changeset(%{status: new_status})
      |> Repo.update()
    end
  end
  
  @doc """
  アクティブプロジェクトの月次収益を計算
  """
  @spec calculate_monthly_revenue(keyword()) :: Decimal.t()
  def calculate_monthly_revenue(opts \\ []) do
    include_risk_adjustment = Keyword.get(opts, :risk_adjusted, true)
    
    query = from p in Project,
      where: p.status in [:active, :pending],
      select: p
    
    projects = Repo.all(query)
    
    if include_risk_adjustment do
      projects
      |> Enum.map(&Project.risk_adjusted_revenue/1)
      |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
    else
      projects
      |> Enum.map(& &1.monthly_revenue)
      |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
    end
  end
  
  @doc """
  リスクレベル別のプロジェクト統計を取得
  """
  @spec get_projects_by_risk_level() :: map()
  def get_projects_by_risk_level do
    query = from p in Project,
      group_by: p.risk_level,
      select: {p.risk_level, count(p.id)}
    
    query
    |> Repo.all()
    |> Enum.into(%{})
  end
  
  @doc """
  プロジェクト統計サマリーを取得
  """
  @spec get_project_statistics() :: map()
  def get_project_statistics do
    %{
      total_projects: count_projects(),
      active_projects: count_projects(status: [:active]),
      total_monthly_revenue: calculate_monthly_revenue(risk_adjusted: false),
      risk_adjusted_revenue: calculate_monthly_revenue(risk_adjusted: true),
      by_risk_level: get_projects_by_risk_level(),
      by_status: get_projects_by_status()
    }
  end
  
  # =====================================
  # Private Functions
  # =====================================
  
  defp count_projects(filters \\ []) do
    query = from p in Project
    
    query = case Keyword.get(filters, :status) do
      nil -> query
      statuses -> from p in query, where: p.status in ^statuses
    end
    
    Repo.aggregate(query, :count, :id)
  end
  
  defp get_projects_by_status do
    from(p in Project,
      group_by: p.status,
      select: {p.status, count(p.id)}
    )
    |> Repo.all()
    |> Enum.into(%{})
  end
end
```

### 2. ProjectQuery モジュール (`lib/cash_flow_api/projects/project_query.ex`)

```elixir
defmodule CashFlowApi.Projects.ProjectQuery do
  @moduledoc """
  プロジェクトクエリの構築と最適化
  
  このモジュールは複雑なクエリロジックを分離し、
  再利用可能なクエリビルダー関数を提供します。
  """
  
  import Ecto.Query
  alias CashFlowApi.Projects.Project
  
  @doc """
  基本クエリを返す
  """
  @spec base_query() :: Ecto.Query.t()
  def base_query do
    from(p in Project)
  end
  
  @doc """
  フィルタを適用
  """
  @spec filter(Ecto.Query.t(), map()) :: Ecto.Query.t()
  def filter(query, filters) when is_map(filters) do
    query
    |> filter_by_status(filters["status"])
    |> filter_by_client(filters["client"])
    |> filter_by_contract_type(filters["contract_type"])
    |> filter_by_risk_level(filters["risk_level"])
    |> filter_by_date_range(
      filters["start_date_from"], 
      filters["start_date_to"]
    )
    |> filter_by_probability_range(
      filters["probability_min"],
      filters["probability_max"]
    )
    |> filter_by_revenue_range(
      filters["revenue_min"],
      filters["revenue_max"]
    )
    |> search(filters["q"] || filters["search"])
  end
  
  @doc """
  ソートを適用
  """
  @spec sort(Ecto.Query.t(), list()) :: Ecto.Query.t()
  def sort(query, sort_params) when is_list(sort_params) do
    Enum.reduce(sort_params, query, fn sort_param, acc ->
      apply_sort(acc, sort_param)
    end)
  end
  
  def sort(query, _), do: query
  
  @doc """
  検索条件を適用（名前とクライアント名）
  """
  @spec search(Ecto.Query.t(), String.t() | nil) :: Ecto.Query.t()
  def search(query, nil), do: query
  def search(query, ""), do: query
  def search(query, term) when is_binary(term) do
    search_term = "%#{term}%"
    
    from p in query,
      where: ilike(p.name, ^search_term) or 
             ilike(p.client, ^search_term)
  end
  
  # =====================================
  # Private Filter Functions
  # =====================================
  
  defp filter_by_status(query, nil), do: query
  defp filter_by_status(query, status) when is_binary(status) do
    from p in query, where: p.status == ^String.to_atom(status)
  end
  defp filter_by_status(query, statuses) when is_list(statuses) do
    atom_statuses = Enum.map(statuses, &String.to_atom/1)
    from p in query, where: p.status in ^atom_statuses
  end
  
  defp filter_by_client(query, nil), do: query
  defp filter_by_client(query, ""), do: query
  defp filter_by_client(query, client) do
    from p in query, where: ilike(p.client, ^"%#{client}%")
  end
  
  defp filter_by_contract_type(query, nil), do: query
  defp filter_by_contract_type(query, type) when is_binary(type) do
    from p in query, where: p.contract_type == ^String.to_atom(type)
  end
  defp filter_by_contract_type(query, types) when is_list(types) do
    atom_types = Enum.map(types, &String.to_atom/1)
    from p in query, where: p.contract_type in ^atom_types
  end
  
  defp filter_by_risk_level(query, nil), do: query
  defp filter_by_risk_level(query, level) when is_binary(level) do
    from p in query, where: p.risk_level == ^String.to_atom(level)
  end
  
  defp filter_by_date_range(query, nil, nil), do: query
  defp filter_by_date_range(query, from_date, nil) do
    case Date.from_iso8601(from_date) do
      {:ok, date} -> from p in query, where: p.start_date >= ^date
      _ -> query
    end
  end
  defp filter_by_date_range(query, nil, to_date) do
    case Date.from_iso8601(to_date) do
      {:ok, date} -> from p in query, where: p.start_date <= ^date
      _ -> query
    end
  end
  defp filter_by_date_range(query, from_date, to_date) do
    with {:ok, from} <- Date.from_iso8601(from_date),
         {:ok, to} <- Date.from_iso8601(to_date) do
      from p in query,
        where: p.start_date >= ^from and p.start_date <= ^to
    else
      _ -> query
    end
  end
  
  defp filter_by_probability_range(query, nil, nil), do: query
  defp filter_by_probability_range(query, min, nil) when is_binary(min) do
    case Integer.parse(min) do
      {value, _} -> from p in query, where: p.probability >= ^value
      _ -> query
    end
  end
  defp filter_by_probability_range(query, nil, max) when is_binary(max) do
    case Integer.parse(max) do
      {value, _} -> from p in query, where: p.probability <= ^value
      _ -> query
    end
  end
  defp filter_by_probability_range(query, min, max) do
    with {min_val, _} <- Integer.parse(min),
         {max_val, _} <- Integer.parse(max) do
      from p in query,
        where: p.probability >= ^min_val and p.probability <= ^max_val
    else
      _ -> query
    end
  end
  
  defp filter_by_revenue_range(query, nil, nil), do: query
  defp filter_by_revenue_range(query, min, nil) when is_binary(min) do
    case Decimal.parse(min) do
      {:ok, value} -> from p in query, where: p.monthly_revenue >= ^value
      _ -> query
    end
  end
  defp filter_by_revenue_range(query, nil, max) when is_binary(max) do
    case Decimal.parse(max) do
      {:ok, value} -> from p in query, where: p.monthly_revenue <= ^value
      _ -> query
    end
  end
  defp filter_by_revenue_range(query, min, max) do
    with {:ok, min_val} <- Decimal.parse(min),
         {:ok, max_val} <- Decimal.parse(max) do
      from p in query,
        where: p.monthly_revenue >= ^min_val and p.monthly_revenue <= ^max_val
    else
      _ -> query
    end
  end
  
  defp apply_sort(query, sort_param) when is_binary(sort_param) do
    case sort_param do
      "-" <> field -> 
        field_atom = String.to_atom(field)
        from p in query, order_by: [desc: ^field_atom]
      field -> 
        field_atom = String.to_atom(field)
        from p in query, order_by: [asc: ^field_atom]
    end
  end
  defp apply_sort(query, _), do: query
end
```

## 📋 実装時の注意点

### 1. エラーハンドリングの統一
```elixir
# 良い例：一貫したエラー形式
{:ok, result} | {:error, :not_found}
{:ok, result} | {:error, %Ecto.Changeset{}}

# 悪い例：不統一なエラー
{:ok, result} | {:error, "not found"}
{:ok, result} | nil
```

### 2. パフォーマンス考慮
```elixir
# N+1問題の回避
def list_projects_with_associations do
  Project
  |> preload([:expenses, :fundings])  # 将来の実装
  |> Repo.all()
end

# インデックスの活用
# filter_by_status, filter_by_date_range等はインデックスを利用
```

### 3. 型安全性
```elixir
# String -> Atom変換は慎重に
String.to_atom(status)  # 危険：atom exhaustion
String.to_existing_atom(status)  # 安全だが、存在確認必要

# 推奨：明示的な変換
defp parse_status("active"), do: :active
defp parse_status("pending"), do: :pending
defp parse_status(_), do: nil
```

---

## ✅ 完了確認チェックリスト

### 実装完了
- [ ] projects.ex 作成（全CRUD関数）
- [ ] project_query.ex 作成（フィルタ/ソート）
- [ ] projects_test.exs 作成（全機能テスト）

### 品質確認
- [ ] mix test 全パス
- [ ] mix format 実行
- [ ] mix credo --strict 警告なし
- [ ] mix dialyzer 型チェック通過

### 統合確認
- [ ] フィルタ機能動作確認
- [ ] ソート機能動作確認  
- [ ] ページネーション動作確認
- [ ] エラーケース確認

---

この詳細設計とコード例を参考に、Issue #6の実装を進めてください。
