defmodule CashFlowApi.Core.Filtering do
  @moduledoc """
  フィルタリング機能を提供する純粋関数群。
  
  HTTPクエリパラメータからフィルタ条件を解析し、
  Ecto.Queryに適用可能な形式に変換する。
  
  ## 使用例
  
      iex> params = %{"filter" => %{"status" => "active", "amount_gte" => "1000"}}
      iex> filters = Core.Filtering.parse(params)
      %{"status" => "active", "amount_gte" => "1000"}
      
      iex> query |> Core.Filtering.apply_filters(filters, allowed: [:status, :amount])
      #Ecto.Query<...>
  """
  
  import Ecto.Query
  
  @type params :: map()
  @type filters :: map()
  @type query :: Ecto.Query.t() | Ecto.Queryable.t()
  @type options :: keyword()
  
  @doc """
  HTTPパラメータからフィルタを解析する。
  
  対応フォーマット:
  - filter[field]=value
  - filter[field][]=value1&filter[field][]=value2
  - filter[field_gte]=value （以上）
  - filter[field_lte]=value （以下）
  - filter[field_from]=value （開始）
  - filter[field_to]=value （終了）
  
  ## 例
  
      iex> Core.Filtering.parse(%{"filter" => %{"status" => "active"}})
      %{"status" => "active"}
      
      iex> Core.Filtering.parse(%{"filter[status]" => "active", "filter[amount_gte]" => "1000"})
      %{"status" => "active", "amount_gte" => "1000"}
  """
  @spec parse(params()) :: filters()
  def parse(params) when is_map(params) do
    # filter パラメータがネストされている場合
    case Map.get(params, "filter") do
      nil ->
        # filter[field] 形式のパラメータを解析
        params
        |> Enum.filter(fn {key, _} -> String.starts_with?(key, "filter[") end)
        |> Enum.map(fn {key, value} ->
          field = key
          |> String.replace_prefix("filter[", "")
          |> String.replace_suffix("]", "")
          |> String.replace("][", "_")
          
          {field, normalize_value(value)}
        end)
        |> Map.new()
      
      filter when is_map(filter) ->
        # ネストされたフィルタを正規化
        filter
        |> Enum.map(fn {key, value} -> {key, normalize_value(value)} end)
        |> Map.new()
      
      _ ->
        %{}
    end
  end
  def parse(_), do: %{}
  
  @doc """
  フィルタをクエリに適用する。
  
  ## オプション
  
  - `:allowed` - 許可するフィールドのリスト
  - `:schema` - スキーマモジュール（型変換用）
  - `:custom` - カスタムフィルタ関数のマップ
  
  ## 例
  
      query
      |> Core.Filtering.apply_filters(filters, 
          allowed: [:status, :client, :start_date_from, :start_date_to],
          schema: Project)
  """
  @spec apply_filters(query(), filters(), options()) :: query()
  def apply_filters(query, filters, opts \\ [])
  def apply_filters(query, filters, _opts) when map_size(filters) == 0, do: query
  def apply_filters(query, filters, opts) do
    allowed = Keyword.get(opts, :allowed, [])
    custom = Keyword.get(opts, :custom, %{})
    
    filters
    |> sanitize_filters(allowed)
    |> Enum.reduce(query, fn {field, value}, acc ->
      apply_filter(acc, field, value, custom)
    end)
  end
  
  @doc """
  フィルタの値を正規化する。
  
  ## 例
  
      iex> Core.Filtering.normalize_value(["active", "pending"])
      ["active", "pending"]
      
      iex> Core.Filtering.normalize_value("")
      nil
  """
  @spec normalize_value(any()) :: any()
  def normalize_value(value) when is_list(value) do
    value
    |> Enum.map(&normalize_value/1)
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> nil
      list -> list
    end
  end
  def normalize_value(""), do: nil
  def normalize_value(value), do: value
  
  @doc """
  許可されたフィールドのみを残す。
  
  ## 例
  
      iex> Core.Filtering.sanitize_filters(%{"status" => "active", "unknown" => "value"}, [:status])
      %{"status" => "active"}
  """
  @spec sanitize_filters(filters(), list(atom() | String.t())) :: filters()
  def sanitize_filters(filters, []), do: filters
  def sanitize_filters(filters, allowed) do
    allowed_strings = Enum.map(allowed, &to_string/1)
    
    filters
    |> Enum.filter(fn {key, _} ->
      base_key = extract_base_field(key)
      Enum.member?(allowed_strings, base_key)
    end)
    |> Map.new()
  end
  
  # 個別のフィルタ適用ロジック
  defp apply_filter(query, field, value, custom) do
    # カスタムフィルタが定義されている場合
    case Map.get(custom, field) do
      nil ->
        apply_standard_filter(query, field, value)
      
      custom_fn when is_function(custom_fn, 2) ->
        custom_fn.(query, value)
      
      custom_fn when is_function(custom_fn, 3) ->
        custom_fn.(query, field, value)
    end
  end
  
  # 標準的なフィルタパターンの適用
  defp apply_standard_filter(query, field, value) do
    cond do
      # 範囲指定: field_gte (greater than or equal)
      String.ends_with?(field, "_gte") ->
        base_field = String.replace_suffix(field, "_gte", "")
        apply_gte_filter(query, base_field, value)
      
      # 範囲指定: field_gt (greater than)
      String.ends_with?(field, "_gt") ->
        base_field = String.replace_suffix(field, "_gt", "")
        apply_gt_filter(query, base_field, value)
      
      # 範囲指定: field_lte (less than or equal)
      String.ends_with?(field, "_lte") ->
        base_field = String.replace_suffix(field, "_lte", "")
        apply_lte_filter(query, base_field, value)
      
      # 範囲指定: field_lt (less than)
      String.ends_with?(field, "_lt") ->
        base_field = String.replace_suffix(field, "_lt", "")
        apply_lt_filter(query, base_field, value)
      
      # 日付範囲: field_from
      String.ends_with?(field, "_from") ->
        base_field = String.replace_suffix(field, "_from", "")
        apply_from_filter(query, base_field, value)
      
      # 日付範囲: field_to
      String.ends_with?(field, "_to") ->
        base_field = String.replace_suffix(field, "_to", "")
        apply_to_filter(query, base_field, value)
      
      # NULL チェック: field_null
      String.ends_with?(field, "_null") ->
        base_field = String.replace_suffix(field, "_null", "")
        apply_null_filter(query, base_field, value)
      
      # LIKE 検索: field_like
      String.ends_with?(field, "_like") ->
        base_field = String.replace_suffix(field, "_like", "")
        apply_like_filter(query, base_field, value)
      
      # 配列の場合: IN句
      is_list(value) ->
        apply_in_filter(query, field, value)
      
      # 通常の等価フィルタ
      true ->
        apply_eq_filter(query, field, value)
    end
  end
  
  defp apply_eq_filter(query, field, value) do
    field_atom = String.to_existing_atom(field)
    from(q in query, where: field(q, ^field_atom) == ^value)
  rescue
    ArgumentError -> query
  end
  
  defp apply_in_filter(query, field, values) do
    field_atom = String.to_existing_atom(field)
    from(q in query, where: field(q, ^field_atom) in ^values)
  rescue
    ArgumentError -> query
  end
  
  defp apply_gte_filter(query, field, value) do
    field_atom = String.to_existing_atom(field)
    from(q in query, where: field(q, ^field_atom) >= ^value)
  rescue
    ArgumentError -> query
  end
  
  defp apply_gt_filter(query, field, value) do
    field_atom = String.to_existing_atom(field)
    from(q in query, where: field(q, ^field_atom) > ^value)
  rescue
    ArgumentError -> query
  end
  
  defp apply_lte_filter(query, field, value) do
    field_atom = String.to_existing_atom(field)
    from(q in query, where: field(q, ^field_atom) <= ^value)
  rescue
    ArgumentError -> query
  end
  
  defp apply_lt_filter(query, field, value) do
    field_atom = String.to_existing_atom(field)
    from(q in query, where: field(q, ^field_atom) < ^value)
  rescue
    ArgumentError -> query
  end
  
  defp apply_from_filter(query, field, value) do
    field_atom = String.to_existing_atom(field)
    from(q in query, where: field(q, ^field_atom) >= ^value)
  rescue
    ArgumentError -> query
  end
  
  defp apply_to_filter(query, field, value) do
    field_atom = String.to_existing_atom(field)
    from(q in query, where: field(q, ^field_atom) <= ^value)
  rescue
    ArgumentError -> query
  end
  
  defp apply_null_filter(query, field, value) do
    field_atom = String.to_existing_atom(field)
    
    case value do
      v when v in ["true", true, "1", 1] ->
        from(q in query, where: is_nil(field(q, ^field_atom)))
      
      v when v in ["false", false, "0", 0] ->
        from(q in query, where: not is_nil(field(q, ^field_atom)))
      
      _ ->
        query
    end
  rescue
    ArgumentError -> query
  end
  
  defp apply_like_filter(query, field, value) do
    field_atom = String.to_existing_atom(field)
    pattern = "%#{value}%"
    from(q in query, where: ilike(field(q, ^field_atom), ^pattern))
  rescue
    ArgumentError -> query
  end
  
  defp extract_base_field(field) do
    field
    |> String.replace(~r/_(gte|gt|lte|lt|from|to|null|like)$/, "")
  end
  
  @doc """
  複数の条件を OR で結合するフィルタを構築する。
  
  ## 例
  
      query
      |> Core.Filtering.or_where([
        %{"status" => "active"},
        %{"priority" => "high"}
      ])
  """
  @spec or_where(query(), list(filters())) :: query()
  def or_where(query, conditions) when is_list(conditions) do
    case build_or_conditions(conditions) do
      nil -> query
      dynamic_query -> from(q in query, where: ^dynamic_query)
    end
  end
  
  defp build_or_conditions([]), do: nil
  defp build_or_conditions([condition | rest]) do
    base = build_condition(condition)
    
    Enum.reduce(rest, base, fn condition, acc ->
      dynamic([q], ^acc or ^build_condition(condition))
    end)
  end
  
  defp build_condition(filters) when is_map(filters) do
    Enum.reduce(filters, dynamic(true), fn {field, value}, acc ->
      field_atom = String.to_existing_atom(field)
      dynamic([q], ^acc and field(q, ^field_atom) == ^value)
    end)
  rescue
    ArgumentError -> dynamic(true)
  end
end
