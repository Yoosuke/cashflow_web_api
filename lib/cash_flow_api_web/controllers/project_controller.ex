defmodule CashFlowApiWeb.ProjectController do
  @moduledoc """
  プロジェクトリソースのためのRESTful APIコントローラ。
  
  プロジェクト収益管理のCRUD操作を処理し、
  フィルタリング、ソート、ページネーションをサポート。
  
  ## 認証・認可
  
  全エンドポイントはJWT認証が必要。
  各アクションの権限：
  
  - index/show: viewer以上
  - create: analyst以上
  - update/delete: admin以上
  """
  use CashFlowApiWeb, :controller
  use OpenApiSpex.ControllerSpecs
  
  alias CashFlowApi.Projects
  alias CashFlowApi.Projects.Project
  alias CashFlowApi.Auth.Policy
  alias CashFlowApiWeb.Schemas.{ProjectSchemas, CommonSchemas}
  alias OpenApiSpex.Schema
  
  import CashFlowApiWeb.ErrorHelpers
  
  require Logger
  
  action_fallback CashFlowApiWeb.FallbackController
  
  tags ["Projects"]
  security [%{"BearerAuth" => []}]
  
  # OpenAPI仕様
  operation :index,
    summary: "List projects",
    parameters: [
      page_size: [in: :query, schema: %Schema{type: :integer, default: 20}],
      cursor: [in: :query, schema: %Schema{type: :string}],
      "filter[status]": [in: :query, schema: %Schema{type: :string, enum: ["active", "pending", "completed", "paused"]}],
      "filter[client]": [in: :query, schema: %Schema{type: :string}],
      "filter[contract_type]": [in: :query, schema: %Schema{type: :string}],
      "filter[risk_level]": [in: :query, schema: %Schema{type: :string}],
      "filter[start_date_from]": [in: :query, schema: %Schema{type: :string, format: :date}],
      "filter[start_date_to]": [in: :query, schema: %Schema{type: :string, format: :date}],
      "filter[probability_min]": [in: :query, schema: %Schema{type: :integer}],
      "filter[probability_max]": [in: :query, schema: %Schema{type: :integer}],
      "filter[revenue_min]": [in: :query, schema: %Schema{type: :number}],
      "filter[revenue_max]": [in: :query, schema: %Schema{type: :number}],
      search: [in: :query, schema: %Schema{type: :string}],
      sort: [in: :query, schema: %Schema{type: :string}]
    ],
    responses: [
      ok: {"Projects list", "application/json", ProjectSchemas.ProjectListResponse},
      unauthorized: CommonSchemas.unauthorized_response(),
      forbidden: CommonSchemas.forbidden_response()
    ]
  
  @doc """
  プロジェクト一覧取得。
  
  フィルタ、ソート、ページネーション、検索をサポート。
  """
  def index(conn, params) do
    # 認可チェック
    if Policy.can?(conn.assigns.current_user, :read, :projects) do
      # パラメータ構築
      list_params = build_list_params(params)
      
      case Projects.list_projects(list_params) do
        {:ok, result} ->
          render(conn, :index, projects: result)
        
        {:error, reason} ->
          Logger.error("Failed to list projects: #{inspect(reason)}")
          conn
          |> put_status(:unprocessable_entity)
          |> render(:error, error: reason)
      end
    else
      conn
      |> put_status(:forbidden)
      |> render(:error, error: :forbidden)
    end
  end
  
  operation :show,
    summary: "Get project by ID",
    parameters: [
      id: [in: :path, schema: %Schema{type: :string, format: :uuid}]
    ],
    responses: [
      ok: {"Project details", "application/json", ProjectSchemas.ProjectResponse},
      not_found: CommonSchemas.not_found_response(),
      unauthorized: CommonSchemas.unauthorized_response(),
      forbidden: CommonSchemas.forbidden_response()
    ]
  
  @doc """
  プロジェクト詳細取得。
  """
  def show(conn, %{"id" => id}) do
    with :ok <- authorize(conn, :read, :projects),
         {:ok, project} <- Projects.get_project(id) do
      render(conn, :show, project: project)
    else
      {:error, :forbidden} ->
        conn
        |> put_status(:forbidden)
        |> render(:error, error: :forbidden)
        
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> render(:error, error: :not_found)
    end
  end
  
  operation :create,
    summary: "Create a new project",
    request_body: {"Project data", "application/json", ProjectSchemas.ProjectInput, required: true},
    responses: [
      created: {"Project created", "application/json", ProjectSchemas.ProjectResponse},
      unprocessable_entity: CommonSchemas.validation_error_response(),
      unauthorized: CommonSchemas.unauthorized_response(),
      forbidden: CommonSchemas.forbidden_response()
    ]
  
  @doc """
  新規プロジェクト作成。
  
  analyst以上の権限が必要。
  """
  def create(conn, params) do
    with :ok <- authorize(conn, :create, :projects),
         {:ok, project} <- Projects.create_project(params) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/v1/projects/#{project.id}")
      |> render(:show, project: project)
    else
      {:error, :forbidden} ->
        conn
        |> put_status(:forbidden)
        |> render(:error, error: :forbidden)
        
      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, changeset: changeset)
        
      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, error: reason)
    end
  end
  
  operation :update,
    summary: "Update project",
    parameters: [
      id: [in: :path, schema: %Schema{type: :string, format: :uuid}]
    ],
    request_body: {"Project data", "application/json", ProjectSchemas.ProjectInput, required: true},
    responses: [
      ok: {"Project updated", "application/json", ProjectSchemas.ProjectResponse},
      not_found: CommonSchemas.not_found_response(),
      unprocessable_entity: CommonSchemas.validation_error_response(),
      unauthorized: CommonSchemas.unauthorized_response(),
      forbidden: CommonSchemas.forbidden_response()
    ]
  
  @doc """
  プロジェクト更新。
  
  admin以上の権限が必要。
  """
  def update(conn, %{"id" => id} = params) do
    with :ok <- authorize(conn, :update, :projects),
         {:ok, project} <- Projects.get_project(id),
         {:ok, updated_project} <- Projects.update_project(project, params) do
      render(conn, :show, project: updated_project)
    else
      {:error, :forbidden} ->
        conn
        |> put_status(:forbidden)
        |> render(:error, error: :forbidden)
        
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> render(:error, error: :not_found)
        
      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, changeset: changeset)
        
      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, error: reason)
    end
  end
  
  operation :delete,
    summary: "Delete project",
    parameters: [
      id: [in: :path, schema: %Schema{type: :string, format: :uuid}]
    ],
    responses: [
      no_content: "Project deleted",
      not_found: CommonSchemas.not_found_response(),
      unauthorized: CommonSchemas.unauthorized_response(),
      forbidden: CommonSchemas.forbidden_response()
    ]
  
  @doc """
  プロジェクト削除。
  
  admin以上の権限が必要。
  """
  def delete(conn, %{"id" => id}) do
    with :ok <- authorize(conn, :delete, :projects),
         {:ok, project} <- Projects.get_project(id),
         {:ok, _} <- Projects.delete_project(project) do
      send_resp(conn, :no_content, "")
    else
      {:error, :forbidden} ->
        conn
        |> put_status(:forbidden)
        |> render(:error, error: :forbidden)
        
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> render(:error, error: :not_found)
    end
  end
  
  # 追加のカスタムエンドポイント
  
  @doc """
  プロジェクトステータス更新専用エンドポイント。
  """
  def update_status(conn, %{"id" => id, "status" => status}) do
    with :ok <- authorize(conn, :update, :projects),
         {:ok, project} <- Projects.update_project_status(id, status) do
      render(conn, :show, project: project)
    else
      {:error, :forbidden} ->
        conn
        |> put_status(:forbidden)
        |> render(:error, error: :forbidden)
        
      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> render(:error, error: :not_found)
        
      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> render(:error, error: reason)
    end
  end
  
  @doc """
  プロジェクト統計取得エンドポイント。
  """
  def statistics(conn, _params) do
    with :ok <- authorize(conn, :read, :projects) do
      stats = Projects.get_project_statistics()
      render(conn, :statistics, statistics: stats)
    else
      {:error, :forbidden} ->
        conn
        |> put_status(:forbidden)
        |> render(:error, error: :forbidden)
    end
  end
  
  # プライベートヘルパー関数
  
  defp authorize(conn, action, resource) do
    if Policy.can?(conn.assigns.current_user, action, resource) do
      :ok
    else
      {:error, :forbidden}
    end
  end
  
  defp build_list_params(params) do
    # フィルタパラメータ構築
    filters = build_filters(params)
    
    # ソートパラメータ
    sort = Map.get(params, "sort")
    
    # ページネーション
    page_params = %{
      page_size: get_page_size(params),
      cursor: Map.get(params, "cursor")
    }
    
    # 検索パラメータ
    search = Map.get(params, "search")
    
    Keyword.new()
    |> maybe_add(:filters, filters)
    |> maybe_add(:sort, sort)
    |> maybe_add(:page, page_params)
    |> maybe_add(:search, search)
  end
  
  defp build_filters(params) do
    # filter[key] 形式のパラメータを抽出
    params
    |> Enum.filter(fn {key, _} -> String.starts_with?(key, "filter[") end)
    |> Enum.map(fn {key, value} ->
      # "filter[status]" -> "status"
      field = key
              |> String.trim_leading("filter[")
              |> String.trim_trailing("]")
      
      {field, value}
    end)
    |> Map.new()
    |> case do
      empty when empty == %{} -> nil
      filters -> filters
    end
  end
  
  defp get_page_size(params) do
    case Map.get(params, "page_size") do
      nil -> 20
      size when is_binary(size) -> 
        case Integer.parse(size) do
          {num, ""} when num > 0 and num <= 100 -> num
          _ -> 20
        end
      size when is_integer(size) and size > 0 and size <= 100 -> size
      _ -> 20
    end
  end
  
  defp maybe_add(keyword, _key, nil), do: keyword
  defp maybe_add(keyword, _key, empty) when empty == %{}, do: keyword
  defp maybe_add(keyword, key, value), do: Keyword.put(keyword, key, value)
end
