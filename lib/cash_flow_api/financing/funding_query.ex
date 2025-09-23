defmodule CashFlowApi.Financing.FundingQuery do
  @moduledoc """
  Funding用のクエリビルダーモジュール。
  
  フィルタリング、ソート、プリロードなどのクエリ構築を担当。
  """

  import Ecto.Query, warn: false
  alias CashFlowApi.Financing.Funding
  alias CashFlowApi.Core.Sort

  @doc """
  ベースクエリを返す。
  """
  @spec base_query() :: Ecto.Query.t()
  def base_query do
    from(f in Funding)
  end

  @doc """
  IDでフィルタリング。
  """
  @spec by_id(Ecto.Query.t(), String.t()) :: Ecto.Query.t()
  def by_id(query, id) do
    where(query, [f], f.id == ^id)
  end

  @doc """
  フィルタを適用する。

  ## サポートするフィルタ
  - `type` - 資金調達タイプ
  - `source` - 調達元（部分一致）
  - `status` - ステータス
  - `date_from` - 調達日の開始日
  - `date_to` - 調達日の終了日
  - `amount_gte` - 金額の下限
  - `amount_lte` - 金額の上限
  - `project_id` - プロジェクトID
  """
  @spec filter(Ecto.Query.t(), map()) :: Ecto.Query.t()
  def filter(query, filters) when is_map(filters) do
    Enum.reduce(filters, query, &apply_filter/2)
  end
  def filter(query, _), do: query

  defp apply_filter({"type", value}, query) when value != "" do
    where(query, [f], f.type == ^String.to_atom(value))
  end

  defp apply_filter({"source", value}, query) when value != "" do
    search_term = "%#{value}%"
    where(query, [f], ilike(f.source, ^search_term))
  end

  defp apply_filter({"status", value}, query) when value != "" do
    where(query, [f], f.status == ^String.to_atom(value))
  end

  defp apply_filter({"date_from", value}, query) when value != "" do
    case Date.from_iso8601(value) do
      {:ok, date} -> where(query, [f], f.date >= ^date)
      _ -> query
    end
  end

  defp apply_filter({"date_to", value}, query) when value != "" do
    case Date.from_iso8601(value) do
      {:ok, date} -> where(query, [f], f.date <= ^date)
      _ -> query
    end
  end

  defp apply_filter({"amount_gte", value}, query) when value != "" do
    case Decimal.parse(value) do
      {amount, _} -> where(query, [f], f.amount >= ^amount)
      _ -> query
    end
  end

  defp apply_filter({"amount_lte", value}, query) when value != "" do
    case Decimal.parse(value) do
      {amount, _} -> where(query, [f], f.amount <= ^amount)
      _ -> query
    end
  end

  defp apply_filter({"project_id", value}, query) when value != "" do
    if value == "null" do
      where(query, [f], is_nil(f.project_id))
    else
      where(query, [f], f.project_id == ^value)
    end
  end

  defp apply_filter(_, query), do: query

  @doc """
  ソートを適用する。

  ## サポートするソートフィールド
  - `date` - 調達日
  - `amount` - 金額
  - `source` - 調達元
  - `type` - タイプ
  - `status` - ステータス
  - `inserted_at` - 作成日時
  - `updated_at` - 更新日時
  """
  @spec sort(Ecto.Query.t(), String.t() | nil) :: Ecto.Query.t()
  def sort(query, nil), do: order_by(query, [f], desc: f.date, desc: f.inserted_at)
  def sort(query, ""), do: order_by(query, [f], desc: f.date, desc: f.inserted_at)
  
  def sort(query, sort_string) do
    sort_fields = Sort.parse(sort_string)
    
    order_by_clauses = 
      Enum.map(sort_fields, fn {field, direction} ->
        case field do
          "date" -> {direction, dynamic([f], f.date)}
          "amount" -> {direction, dynamic([f], f.amount)}
          "source" -> {direction, dynamic([f], f.source)}
          "type" -> {direction, dynamic([f], f.type)}
          "status" -> {direction, dynamic([f], f.status)}
          "inserted_at" -> {direction, dynamic([f], f.inserted_at)}
          "updated_at" -> {direction, dynamic([f], f.updated_at)}
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
    
    if Enum.empty?(order_by_clauses) do
      order_by(query, [f], desc: f.date, desc: f.inserted_at)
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
  統計情報を取得するクエリ。
  """
  @spec stats_query() :: Ecto.Query.t()
  def stats_query do
    from(f in Funding,
      group_by: [f.type, f.status],
      select: %{
        type: f.type,
        status: f.status,
        count: count(f.id),
        total_amount: sum(f.amount),
        avg_amount: avg(f.amount)
      }
    )
  end

  @doc """
  月次サマリー用のクエリ。
  """
  @spec monthly_summary_query(Date.t(), Date.t()) :: Ecto.Query.t()
  def monthly_summary_query(from_date, to_date) do
    from(f in Funding,
      where: f.date >= ^from_date and f.date <= ^to_date,
      where: f.status == :received,
      group_by: [fragment("date_trunc('month', ?)", f.date), f.type],
      select: %{
        month: fragment("date_trunc('month', ?)", f.date),
        type: f.type,
        total: sum(f.amount),
        count: count(f.id)
      },
      order_by: [asc: fragment("date_trunc('month', ?)", f.date)]
    )
  end
end
