defmodule CashFlow.Tools.ToolQuery do
  @moduledoc """
  Toolクエリビルダー：読み取り最適化
  """

  import Ecto.Query, warn: false

  @doc """
  フィルタリング
  """
  @spec filter(Ecto.Query.t(), map()) :: Ecto.Query.t()
  def filter(query, filters) when is_map(filters) do
    Enum.reduce(filters, query, &apply_filter/2)
  end

  defp apply_filter({:status, value}, query) when not is_nil(value) do
    from t in query, where: t.status == ^value
  end

  defp apply_filter({:category, value}, query) when not is_nil(value) do
    from t in query, where: t.category == ^value
  end

  defp apply_filter({:vendor, value}, query) when not is_nil(value) do
    from t in query, where: ilike(t.vendor, ^"%#{value}%")
  end

  defp apply_filter({:name, value}, query) when not is_nil(value) do
    from t in query, where: ilike(t.name, ^"%#{value}%")
  end

  defp apply_filter({:monthly_cost_min, value}, query) when not is_nil(value) do
    from t in query, where: t.monthly_cost >= ^value
  end

  defp apply_filter({:monthly_cost_max, value}, query) when not is_nil(value) do
    from t in query, where: t.monthly_cost <= ^value
  end

  defp apply_filter({:contract_end_date_from, value}, query) when not is_nil(value) do
    from t in query, where: t.contract_end_date >= ^value
  end

  defp apply_filter({:contract_end_date_to, value}, query) when not is_nil(value) do
    from t in query, where: t.contract_end_date <= ^value
  end

  defp apply_filter(_, query), do: query

  @doc """
  ソート
  """
  @spec sort(Ecto.Query.t(), keyword() | list()) :: Ecto.Query.t()
  def sort(query, sort_params) when is_list(sort_params) do
    Enum.reduce(sort_params, query, fn
      {:desc, field}, acc -> from t in acc, order_by: [desc: ^field]
      {:asc, field}, acc -> from t in acc, order_by: [asc: ^field]
      {field, :desc}, acc -> from t in acc, order_by: [desc: ^field]
      {field, :asc}, acc -> from t in acc, order_by: [asc: ^field]
      field, acc when is_atom(field) -> from t in acc, order_by: [asc: ^field]
    end)
  end

  def sort(query, _), do: from(t in query, order_by: [desc: :updated_at])
end
