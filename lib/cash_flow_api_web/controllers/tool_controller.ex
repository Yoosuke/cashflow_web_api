defmodule CashFlowApiWeb.ToolController do
  @moduledoc """
  Tool API コントローラー
  """
  use CashFlowApiWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias CashFlow.Tools
  alias CashFlow.Core.{Pagination, Filtering, Sort}

  tags ["Tools"]
  security [%{"BearerAuth" => []}]
  
  action_fallback CashFlowApiWeb.FallbackController

  @doc """
  ツール一覧取得
  GET /api/v1/tools
  """
  def index(conn, params) do
    with {:ok, filters} <- parse_filters(params),
         sort <- Sort.parse(params["sort"], default: "-updated_at"),
         page_opts <- Pagination.parse_params(params),
         {:ok, result} <- Tools.list_tools(
           filters: filters, 
           sort: sort, 
           page: page_opts
         ) do
      render(conn, :index, result)
    end
  end

  @doc """
  ツール詳細取得
  GET /api/v1/tools/:id
  """
  def show(conn, %{"id" => id}) do
    with {:ok, tool} <- Tools.get_tool(id) do
      render(conn, :show, tool: tool)
    end
  end

  @doc """
  ツール作成
  POST /api/v1/tools
  """
  def create(conn, params) do
    with {:ok, tool} <- Tools.create_tool(params) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/v1/tools/#{tool.id}")
      |> render(:show, tool: tool)
    end
  end

  @doc """
  ツール更新
  PUT /api/v1/tools/:id
  """
  def update(conn, %{"id" => id} = params) do
    update_params = Map.drop(params, ["id"])
    
    with {:ok, tool} <- Tools.update_tool(id, update_params) do
      render(conn, :show, tool: tool)
    end
  end

  @doc """
  ツール削除
  DELETE /api/v1/tools/:id
  """
  def delete(conn, %{"id" => id}) do
    with {:ok, _tool} <- Tools.delete_tool(id) do
      send_resp(conn, :no_content, "")
    end
  end

  @doc """
  カテゴリ別集計
  GET /api/v1/tools/stats/by_category
  """
  def by_category(conn, _params) do
    with {:ok, stats} <- Tools.tools_by_category() do
      json(conn, %{data: stats})
    end
  end

  @doc """
  コスト合計
  GET /api/v1/tools/stats/total_cost
  """
  def total_cost(conn, params) do
    filters = parse_status_filter(params)
    
    with {:ok, total} <- Tools.total_monthly_cost(filters) do
      json(conn, %{
        data: %{
          total_monthly_cost: Decimal.to_string(total)
        }
      })
    end
  end

  @doc """
  ROI計算
  GET /api/v1/tools/:id/roi
  """
  def calculate_roi(conn, %{"id" => id} = params) do
    opts = parse_roi_options(params)
    
    with {:ok, roi_data} <- Tools.calculate_roi(id, opts) do
      json(conn, %{data: roi_data})
    end
  end

  @doc """
  複数ツールのROI計算
  POST /api/v1/tools/roi/batch
  """
  def batch_roi(conn, %{"tool_ids" => tool_ids} = params) when is_list(tool_ids) do
    opts = parse_roi_options(params)
    
    with {:ok, results} <- Tools.calculate_multiple_roi(tool_ids, opts) do
      json(conn, %{data: results})
    end
  end

  def batch_roi(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{errors: [%{
      status: "400",
      code: "invalid_param",
      title: "Invalid parameters",
      detail: "tool_ids must be an array"
    }]})
  end

  # Private functions

  defp parse_filters(params) do
    filters = %{}
    |> maybe_add_filter(:status, get_in(params, ["filter", "status"]))
    |> maybe_add_filter(:category, get_in(params, ["filter", "category"]))
    |> maybe_add_filter(:vendor, get_in(params, ["filter", "vendor"]))
    |> maybe_add_filter(:name, get_in(params, ["filter", "name"]))
    |> maybe_add_filter(:monthly_cost_min, get_in(params, ["filter", "monthly_cost_min"]))
    |> maybe_add_filter(:monthly_cost_max, get_in(params, ["filter", "monthly_cost_max"]))
    
    {:ok, filters}
  rescue
    _ -> {:ok, %{}}
  end

  defp maybe_add_filter(filters, _key, nil), do: filters
  defp maybe_add_filter(filters, key, value), do: Map.put(filters, key, value)

  defp parse_status_filter(params) do
    case get_in(params, ["filter", "status"]) do
      nil -> []
      status -> [status: status]
    end
  rescue
    _ -> []
  end

  defp parse_roi_options(params) do
    opts = []
    
    if hourly_rate = params["hourly_rate"] do
      opts = Keyword.put(opts, :hourly_rate, Decimal.new(hourly_rate))
    end
    
    if window = params["window_months"] do
      opts = Keyword.put(opts, :window_months, String.to_integer(window))
    end
    
    opts
  end
end
