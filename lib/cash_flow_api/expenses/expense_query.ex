defmodule CashFlowApi.Expenses.ExpenseQuery do
  @moduledoc """
  Expense用のクエリビルダーモジュール。
  
  フィルタリング、ソート、プリロードなどのクエリ構築を担当。
  """

  import Ecto.Query, warn: false
  alias CashFlowApi.Expenses.Expense
  alias CashFlowApi.Core.Sort

  @doc """
  ベースクエリを返す。
  """
  @spec base_query() :: Ecto.Query.t()
  def base_query do
    from(e in Expense)
  end

  @doc """
  IDでフィルタリング。
  """
  @spec by_id(Ecto.Query.t(), String.t()) :: Ecto.Query.t()
  def by_id(query, id) do
    where(query, [e], e.id == ^id)
  end

  @doc """
  フィルタを適用する。

  ## サポートするフィルタ
  - `name` - 経費名（部分一致）
  - `category` - カテゴリ
  - `vendor` - ベンダー名（部分一致）
  - `frequency` - 頻度
  - `priority` - 優先度
  - `is_essential` - 必須フラグ
  - `is_reducible` - 削減可能フラグ
  - `amount_gte` - 金額の下限
  - `amount_lte` - 金額の上限
  - `start_date_from` - 開始日の開始日
  - `start_date_to` - 開始日の終了日
  - `contract_end_date_from` - 契約終了日の開始日
  - `contract_end_date_to` - 契約終了日の終了日
  """
  @spec filter(Ecto.Query.t(), map()) :: Ecto.Query.t()
  def filter(query, filters) when is_map(filters) do
    Enum.reduce(filters, query, &apply_filter/2)
  end
  def filter(query, _), do: query

  defp apply_filter({"name", value}, query) when value != "" do
    search_term = "%#{value}%"
    where(query, [e], ilike(e.name, ^search_term))
  end

  defp apply_filter({"category", value}, query) when value != "" do
    where(query, [e], e.category == ^String.to_atom(value))
  end

  defp apply_filter({"vendor", value}, query) when value != "" do
    search_term = "%#{value}%"
    where(query, [e], ilike(e.vendor, ^search_term))
  end

  defp apply_filter({"frequency", value}, query) when value != "" do
    where(query, [e], e.frequency == ^String.to_atom(value))
  end

  defp apply_filter({"priority", value}, query) when value != "" do
    where(query, [e], e.priority == ^String.to_atom(value))
  end

  defp apply_filter({"is_essential", value}, query) when value != "" do
    bool_value = value in ["true", "1", true]
    where(query, [e], e.is_essential == ^bool_value)
  end

  defp apply_filter({"is_reducible", value}, query) when value != "" do
    bool_value = value in ["true", "1", true]
    where(query, [e], e.is_reducible == ^bool_value)
  end

  defp apply_filter({"amount_gte", value}, query) when value != "" do
    case Decimal.parse(value) do
      {amount, _} -> where(query, [e], e.amount >= ^amount)
      _ -> query
    end
  end

  defp apply_filter({"amount_lte", value}, query) when value != "" do
    case Decimal.parse(value) do
      {amount, _} -> where(query, [e], e.amount <= ^amount)
      _ -> query
    end
  end

  defp apply_filter({"start_date_from", value}, query) when value != "" do
    case Date.from_iso8601(value) do
      {:ok, date} -> where(query, [e], e.start_date >= ^date)
      _ -> query
    end
  end

  defp apply_filter({"start_date_to", value}, query) when value != "" do
    case Date.from_iso8601(value) do
      {:ok, date} -> where(query, [e], e.start_date <= ^date)
      _ -> query
    end
  end

  defp apply_filter({"contract_end_date_from", value}, query) when value != "" do
    case Date.from_iso8601(value) do
      {:ok, date} -> where(query, [e], e.contract_end_date >= ^date)
      _ -> query
    end
  end

  defp apply_filter({"contract_end_date_to", value}, query) when value != "" do
    case Date.from_iso8601(value) do
      {:ok, date} -> where(query, [e], e.contract_end_date <= ^date)
      _ -> query
    end
  end

  defp apply_filter({"reduction_potential_gte", value}, query) when value != "" do
    case Integer.parse(value) do
      {potential, _} -> where(query, [e], e.reduction_potential >= ^potential)
      _ -> query
    end
  end

  defp apply_filter(_, query), do: query

  @doc """
  ソートを適用する。

  ## サポートするソートフィールド
  - `name` - 経費名
  - `amount` - 金額
  - `category` - カテゴリ
  - `frequency` - 頻度
  - `priority` - 優先度
  - `vendor` - ベンダー
  - `start_date` - 開始日
  - `contract_end_date` - 契約終了日
  - `reduction_potential` - 削減可能性
  - `inserted_at` - 作成日時
  - `updated_at` - 更新日時
  """
  @spec sort(Ecto.Query.t(), String.t() | nil) :: Ecto.Query.t()
  def sort(query, nil), do: order_by(query, [e], desc: e.updated_at)
  def sort(query, ""), do: order_by(query, [e], desc: e.updated_at)
  
  def sort(query, sort_string) do
    sort_fields = Sort.parse(sort_string)
    
    order_by_clauses = 
      Enum.map(sort_fields, fn {field, direction} ->
        case field do
          "name" -> {direction, dynamic([e], e.name)}
          "amount" -> {direction, dynamic([e], e.amount)}
          "category" -> {direction, dynamic([e], e.category)}
          "frequency" -> {direction, dynamic([e], e.frequency)}
          "priority" -> {direction, dynamic([e], e.priority)}
          "vendor" -> {direction, dynamic([e], e.vendor)}
          "start_date" -> {direction, dynamic([e], e.start_date)}
          "contract_end_date" -> {direction, dynamic([e], e.contract_end_date)}
          "reduction_potential" -> {direction, dynamic([e], e.reduction_potential)}
          "inserted_at" -> {direction, dynamic([e], e.inserted_at)}
          "updated_at" -> {direction, dynamic([e], e.updated_at)}
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
    
    if Enum.empty?(order_by_clauses) do
      order_by(query, [e], desc: e.updated_at)
    else
      order_by(query, ^order_by_clauses)
    end
  end

  @doc """
  関連データをプリロードする。
  """
  @spec apply_preload(Ecto.Query.t(), list(atom())) :: Ecto.Query.t()
  def apply_preload(query, []), do: query
  def apply_preload(query, associations) when is_list(associations) do
    preload(query, ^associations)
  end
  def apply_preload(query, association) when is_atom(association) do
    preload(query, ^[association])
  end

  @doc """
  カテゴリ別の統計情報を取得するクエリ。
  """
  @spec category_stats_query() :: Ecto.Query.t()
  def category_stats_query do
    from(e in Expense,
      group_by: e.category,
      select: %{
        category: e.category,
        count: count(e.id),
        total_amount: sum(e.amount),
        avg_amount: avg(e.amount),
        reducible_count: sum(fragment("CASE WHEN ? THEN 1 ELSE 0 END", e.is_reducible)),
        essential_count: sum(fragment("CASE WHEN ? THEN 1 ELSE 0 END", e.is_essential))
      }
    )
  end

  @doc """
  ベンダー別の統計情報を取得するクエリ。
  """
  @spec vendor_stats_query() :: Ecto.Query.t()
  def vendor_stats_query do
    from(e in Expense,
      where: not is_nil(e.vendor),
      group_by: e.vendor,
      select: %{
        vendor: e.vendor,
        count: count(e.id),
        total_amount: sum(e.amount),
        categories: fragment("array_agg(DISTINCT ?)", e.category)
      },
      order_by: [desc: sum(e.amount)]
    )
  end

  @doc """
  削減可能な経費のクエリ。
  """
  @spec reducible_expenses_query() :: Ecto.Query.t()
  def reducible_expenses_query do
    from(e in Expense,
      where: e.is_reducible == true,
      where: e.reduction_potential > 0,
      order_by: [desc: e.reduction_potential, desc: e.amount]
    )
  end

  @doc """
  契約終了が近い経費のクエリ。
  """
  @spec expiring_contracts_query(integer()) :: Ecto.Query.t()
  def expiring_contracts_query(days_ahead \\ 30) do
    cutoff_date = Date.add(Date.utc_today(), days_ahead)
    
    from(e in Expense,
      where: not is_nil(e.contract_end_date),
      where: e.contract_end_date <= ^cutoff_date,
      order_by: [asc: e.contract_end_date]
    )
  end

  @doc """
  必須でない経費のクエリ（コスト削減候補）。
  """
  @spec non_essential_expenses_query() :: Ecto.Query.t()
  def non_essential_expenses_query do
    from(e in Expense,
      where: e.is_essential == false,
      order_by: [desc: e.amount]
    )
  end

  @doc """
  月次経費の集計クエリ。
  """
  @spec monthly_aggregate_query() :: Ecto.Query.t()
  def monthly_aggregate_query do
    from(e in Expense,
      select: %{
        fixed_total: 
          sum(fragment(
            "CASE WHEN ? = 'fixed' AND ? = 'monthly' THEN ? 
                  WHEN ? = 'fixed' AND ? = 'quarterly' THEN ? / 3
                  WHEN ? = 'fixed' AND ? = 'yearly' THEN ? / 12
                  ELSE 0 END",
            e.category, e.frequency, e.amount,
            e.category, e.frequency, e.amount,
            e.category, e.frequency, e.amount
          )),
        variable_total:
          sum(fragment(
            "CASE WHEN ? = 'variable' AND ? = 'monthly' THEN ? 
                  WHEN ? = 'variable' AND ? = 'quarterly' THEN ? / 3
                  WHEN ? = 'variable' AND ? = 'yearly' THEN ? / 12
                  ELSE 0 END",
            e.category, e.frequency, e.amount,
            e.category, e.frequency, e.amount,
            e.category, e.frequency, e.amount
          )),
        project_specific_total:
          sum(fragment(
            "CASE WHEN ? = 'project_specific' AND ? = 'monthly' THEN ? 
                  WHEN ? = 'project_specific' AND ? = 'quarterly' THEN ? / 3
                  WHEN ? = 'project_specific' AND ? = 'yearly' THEN ? / 12
                  ELSE 0 END",
            e.category, e.frequency, e.amount,
            e.category, e.frequency, e.amount,
            e.category, e.frequency, e.amount
          ))
      }
    )
  end
end
