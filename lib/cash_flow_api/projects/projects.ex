defmodule CashFlowApi.Projects do
  @moduledoc """
  Projects context - プロジェクト管理のビジネスロジック層
  
  このモジュールはProjectドメインの公開APIを提供し、
  外部からのデータアクセスを管理します。
  """
  
  import Ecto.Query, warn: false
  
  alias CashFlowApi.Repo
  alias CashFlowApi.Projects.{Project, ProjectQuery}
  alias CashFlowApi.Core.Pagination
  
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
