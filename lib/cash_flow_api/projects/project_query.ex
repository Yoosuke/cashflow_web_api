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
