defmodule CashFlow.Tools do
  @moduledoc """
  Tools コンテキスト：ビジネスツールのドメインロジック
  """

  import Ecto.Query, warn: false
  alias CashFlow.Repo
  alias CashFlow.Tools.{Tool, ToolQuery, ROICalculation}
  alias CashFlow.Core.Pagination

  @doc """
  ツール一覧取得
  """
  @spec list_tools(keyword()) :: {:ok, map()} | {:error, term()}
  def list_tools(opts \\ []) do
    filters = Keyword.get(opts, :filters, %{})
    sort = Keyword.get(opts, :sort, [desc: :updated_at])
    page_opts = Keyword.get(opts, :page, %{})

    base_query = Tool |> ToolQuery.filter(filters) |> ToolQuery.sort(sort)

    case Pagination.paginate(base_query, page_opts, Repo) do
      {:ok, result} -> {:ok, result}
      error -> error
    end
  end

  @doc """
  IDによるツール取得
  """
  @spec get_tool(String.t()) :: {:ok, Tool.t()} | {:error, :not_found}
  def get_tool(id) do
    case Repo.get(Tool, id) do
      nil -> {:error, :not_found}
      tool -> {:ok, tool}
    end
  end

  @doc """
  ツール作成
  """
  @spec create_tool(map()) :: {:ok, Tool.t()} | {:error, Ecto.Changeset.t()}
  def create_tool(attrs \\ %{}) do
    %Tool{}
    |> Tool.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  ツール更新
  """
  @spec update_tool(Tool.t(), map()) :: {:ok, Tool.t()} | {:error, Ecto.Changeset.t() | :not_found}
  def update_tool(%Tool{} = tool, attrs) do
    tool
    |> Tool.changeset(attrs)
    |> Repo.update()
  end

  def update_tool(id, attrs) when is_binary(id) do
    case get_tool(id) do
      {:ok, tool} -> update_tool(tool, attrs)
      error -> error
    end
  end

  @doc """
  ツール削除
  """
  @spec delete_tool(Tool.t() | String.t()) :: {:ok, Tool.t()} | {:error, term()}
  def delete_tool(%Tool{} = tool) do
    Repo.delete(tool)
  end

  def delete_tool(id) when is_binary(id) do
    case get_tool(id) do
      {:ok, tool} -> delete_tool(tool)
      error -> error
    end
  end

  @doc """
  ツールROI計算（基本構造のみ）
  """
  @spec calculate_roi(Tool.t() | String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def calculate_roi(tool_or_id, opts \\ [])

  def calculate_roi(%Tool{} = tool, opts) do
    ROICalculation.calculate(tool, opts)
  end

  def calculate_roi(id, opts) when is_binary(id) do
    case get_tool(id) do
      {:ok, tool} -> calculate_roi(tool, opts)
      error -> error
    end
  end

  @doc """
  複数ツールのROI計算
  """
  @spec calculate_multiple_roi([String.t()], keyword()) :: {:ok, [map()]} | {:error, term()}
  def calculate_multiple_roi(tool_ids, opts \\ []) do
    tools = Repo.all(from t in Tool, where: t.id in ^tool_ids)
    
    results = Enum.map(tools, fn tool ->
      case calculate_roi(tool, opts) do
        {:ok, roi_data} -> %{tool_id: tool.id, tool_name: tool.name, roi_data: roi_data}
        {:error, _} -> nil
      end
    end)
    |> Enum.filter(&(&1 != nil))
    
    {:ok, results}
  end

  @doc """
  カテゴリ別ツール集計
  """
  @spec tools_by_category() :: {:ok, map()}
  def tools_by_category do
    query = from t in Tool,
      where: t.status == :active,
      group_by: t.category,
      select: {t.category, count(t.id), sum(t.monthly_cost)}
    
    results = Repo.all(query)
    |> Enum.map(fn {category, count, total_cost} ->
      %{
        category: category || "Uncategorized",
        count: count,
        total_monthly_cost: total_cost || Decimal.new(0)
      }
    end)
    
    {:ok, results}
  end

  @doc """
  ツールコスト合計
  """
  @spec total_monthly_cost(keyword()) :: {:ok, Decimal.t()}
  def total_monthly_cost(filters \\ []) do
    query = from t in Tool,
      where: t.status == :active
    
    query = if status = filters[:status] do
      from t in query, where: t.status == ^status
    else
      query
    end
    
    total = Repo.one(from t in query, select: sum(t.monthly_cost)) || Decimal.new(0)
    {:ok, total}
  end

  @doc """
  時間節約合計
  """
  @spec total_time_saved(keyword()) :: {:ok, integer()}
  def total_time_saved(_filters \\ []) do
    query = from t in Tool,
      where: t.status == :active
    
    total = Repo.one(from t in query, select: sum(t.time_saved)) || 0
    {:ok, total}
  end
end
