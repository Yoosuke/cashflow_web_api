defmodule CashFlowApi.Core.Sort do
  @moduledoc """
  ソート機能を提供する純粋関数群。
  
  HTTPクエリパラメータからソート条件を解析し、
  Ecto.Queryに適用する。
  
  ## 使用例
  
      iex> params = %{"sort" => "-created_at,name"}
      iex> sort_fields = Core.Sort.parse(params)
      [{:created_at, :desc}, {:name, :asc}]
      
      iex> query |> Core.Sort.apply_sort(sort_fields)
      #Ecto.Query<...>
  """
  
  import Ecto.Query
  
  @type params :: map()
  @type sort_fields :: list({atom(), :asc | :desc})
  @type query :: Ecto.Query.t() | Ecto.Queryable.t()
  @type options :: keyword()
  
  @doc """
  HTTPパラメータからソート条件を解析する。
  
  - マイナス記号（-）で降順を指定
  - カンマ区切りで複数フィールド指定可能
  - デフォルトは昇順（asc）
  
  ## 例
  
      iex> Core.Sort.parse(%{"sort" => "-created_at,name"})
      [{:created_at, :desc}, {:name, :asc}]
      
      iex> Core.Sort.parse(%{"sort" => "status,-amount"}, default: "-updated_at")
      [{:status, :asc}, {:amount, :desc}]
      
      iex> Core.Sort.parse(%{}, default: "-created_at")
      [{:created_at, :desc}]
  """
  @spec parse(params(), options()) :: sort_fields()
  def parse(params, opts \\ [])
  def parse(params, opts) when is_map(params) do
    sort_string = Map.get(params, "sort") || Map.get(params, :sort)
    
    case sort_string do
      nil ->
        # デフォルトソートを適用
        case Keyword.get(opts, :default) do
          nil -> []
          default -> parse_sort_string(default)
        end
      
      "" ->
        []
      
      sort when is_binary(sort) ->
        parse_sort_string(sort)
      
      _ ->
        []
    end
  end
  def parse(_, opts) do
    case Keyword.get(opts, :default) do
      nil -> []
      default -> parse_sort_string(default)
    end
  end
  
  @doc """
  ソート条件をクエリに適用する。
  
  ## オプション
  
  - `:allowed` - 許可するフィールドのリスト
  - `:aliases` - フィールド名のエイリアスマップ
  - `:default` - ソート条件が空の場合のデフォルト
  
  ## 例
  
      query
      |> Core.Sort.apply_sort([{:created_at, :desc}, {:name, :asc}])
      
      query
      |> Core.Sort.apply_sort(sort_fields, 
          allowed: [:name, :created_at, :amount],
          aliases: %{date: :created_at})
  """
  @spec apply_sort(query(), sort_fields(), options()) :: query()
  def apply_sort(query, sort_fields, opts \\ [])
  def apply_sort(query, [], opts) do
    case Keyword.get(opts, :default) do
      nil -> 
        query
      
      default_fields when is_list(default_fields) ->
        apply_sort(query, default_fields, Keyword.delete(opts, :default))
      
      default_string when is_binary(default_string) ->
        default_fields = parse_sort_string(default_string)
        apply_sort(query, default_fields, Keyword.delete(opts, :default))
      
      _ -> 
        query
    end
  end
  def apply_sort(query, sort_fields, opts) when is_list(sort_fields) do
    allowed = Keyword.get(opts, :allowed, [])
    aliases = Keyword.get(opts, :aliases, %{})
    
    sort_fields
    |> sanitize_sort_fields(allowed)
    |> resolve_aliases(aliases)
    |> Enum.reduce(query, fn {field, direction}, acc ->
      apply_order_by(acc, field, direction)
    end)
  end
  
  @doc """
  ソート文字列を解析して構造化する。
  
  ## 例
  
      iex> Core.Sort.parse_sort_string("-created_at,name,-amount")
      [{:created_at, :desc}, {:name, :asc}, {:amount, :desc}]
  """
  @spec parse_sort_string(String.t()) :: sort_fields()
  def parse_sort_string(sort_string) when is_binary(sort_string) do
    sort_string
    |> String.split(",", trim: true)
    |> Enum.map(&parse_sort_field/1)
    |> Enum.reject(&is_nil/1)
  end
  def parse_sort_string(_), do: []
  
  defp parse_sort_field(field) when is_binary(field) do
    field = String.trim(field)
    
    case field do
      "" ->
        nil
      
      "-" <> rest ->
        case String.trim(rest) do
          "" -> nil
          field_name -> {atomize_field(field_name), :desc}
        end
      
      "+" <> rest ->
        case String.trim(rest) do
          "" -> nil
          field_name -> {atomize_field(field_name), :asc}
        end
      
      field_name ->
        {atomize_field(field_name), :asc}
    end
  end
  defp parse_sort_field(_), do: nil
  
  @doc """
  許可されたフィールドのみを残す。
  
  ## 例
  
      iex> Core.Sort.sanitize_sort_fields(
      ...>   [{:status, :asc}, {:unknown, :desc}],
      ...>   [:status, :created_at]
      ...> )
      [{:status, :asc}]
  """
  @spec sanitize_sort_fields(sort_fields(), list(atom())) :: sort_fields()
  def sanitize_sort_fields(sort_fields, []), do: sort_fields
  def sanitize_sort_fields(sort_fields, allowed) do
    sort_fields
    |> Enum.filter(fn {field, _direction} ->
      Enum.member?(allowed, field)
    end)
  end
  
  @doc """
  フィールドエイリアスを解決する。
  
  ## 例
  
      iex> Core.Sort.resolve_aliases(
      ...>   [{:date, :desc}, {:name, :asc}],
      ...>   %{date: :created_at}
      ...> )
      [{:created_at, :desc}, {:name, :asc}]
  """
  @spec resolve_aliases(sort_fields(), map()) :: sort_fields()
  def resolve_aliases(sort_fields, aliases) when map_size(aliases) == 0, do: sort_fields
  def resolve_aliases(sort_fields, aliases) do
    sort_fields
    |> Enum.map(fn {field, direction} ->
      resolved_field = Map.get(aliases, field, field)
      {resolved_field, direction}
    end)
  end
  
  defp apply_order_by(query, field, direction) do
    from(q in query, order_by: [{^direction, field(q, ^field)}])
  rescue
    ArgumentError -> query
  end
  
  defp atomize_field(field) when is_binary(field) do
    String.to_existing_atom(field)
  rescue
    ArgumentError -> String.to_atom(field)
  end
  defp atomize_field(field) when is_atom(field), do: field
  
  @doc """
  複数のソート条件を結合する。
  
  ## 例
  
      iex> Core.Sort.combine([
      ...>   [{:status, :asc}],
      ...>   [{:created_at, :desc}, {:name, :asc}]
      ...> ])
      [{:status, :asc}, {:created_at, :desc}, {:name, :asc}]
  """
  @spec combine(list(sort_fields())) :: sort_fields()
  def combine(sort_lists) when is_list(sort_lists) do
    sort_lists
    |> List.flatten()
    |> Enum.uniq_by(fn {field, _} -> field end)
  end
  
  @doc """
  ソート条件を逆転する。
  
  ## 例
  
      iex> Core.Sort.reverse([{:created_at, :desc}, {:name, :asc}])
      [{:created_at, :asc}, {:name, :desc}]
  """
  @spec reverse(sort_fields()) :: sort_fields()
  def reverse(sort_fields) when is_list(sort_fields) do
    sort_fields
    |> Enum.map(fn
      {field, :asc} -> {field, :desc}
      {field, :desc} -> {field, :asc}
    end)
  end
  
  @doc """
  ソート条件を文字列に変換する。
  
  ## 例
  
      iex> Core.Sort.to_string([{:created_at, :desc}, {:name, :asc}])
      "-created_at,name"
  """
  @spec to_string(sort_fields()) :: String.t()
  def to_string(sort_fields) when is_list(sort_fields) do
    sort_fields
    |> Enum.map(fn
      {field, :desc} -> "-#{field}"
      {field, :asc} -> "#{field}"
    end)
    |> Enum.join(",")
  end
  def to_string(_), do: ""
  
  @doc """
  デフォルトのソート条件を構築する。
  
  ## 例
  
      iex> Core.Sort.default(:created_at, :desc)
      [{:created_at, :desc}]
  """
  @spec default(atom(), :asc | :desc) :: sort_fields()
  def default(field, direction \\ :desc) when is_atom(field) do
    [{field, direction}]
  end
  
  @doc """
  動的ソート条件を構築する。
  ユーザーの権限やコンテキストに応じて異なるソートを適用。
  
  ## 例
  
      Core.Sort.build_dynamic(query, fn
        %{role: :admin} -> [{:priority, :desc}, {:created_at, :desc}]
        %{role: :viewer} -> [{:created_at, :desc}]
        _ -> [{:name, :asc}]
      end, user)
  """
  @spec build_dynamic(query(), function(), any()) :: query()
  def build_dynamic(query, builder_fn, context) when is_function(builder_fn, 1) do
    sort_fields = builder_fn.(context)
    apply_sort(query, sort_fields)
  end
end
