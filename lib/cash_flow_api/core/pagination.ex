defmodule CashFlowApi.Core.Pagination do
  @moduledoc """
  ページネーション機能を提供する純粋関数群。
  
  Cursor方式（推奨）とOffset方式（互換性）の両方をサポート。
  デフォルト20件、最大100件の制限付き。
  
  ## 使用例
  
      # Cursor方式
      iex> params = %{"page" => %{"cursor" => "eyJpZCI6MTIzfQ==", "size" => "20"}}
      iex> {cursor, size} = Core.Pagination.parse(params)
      {"eyJpZCI6MTIzfQ==", 20}
      
      # Offset方式
      iex> params = %{"page" => %{"number" => "2", "size" => "20"}}
      iex> {page, size} = Core.Pagination.parse_offset(params)
      {2, 20}
  """
  
  import Ecto.Query
  alias CashFlowApi.Repo
  
  @type params :: map()
  @type query :: Ecto.Query.t() | Ecto.Queryable.t()
  @type cursor :: String.t() | nil
  @type meta :: map()
  @type options :: keyword()
  
  @default_size 20
  @max_size 100
  @min_size 1
  
  @doc """
  HTTPパラメータからページネーション情報を解析する（Cursor方式）。
  
  ## 例
  
      iex> Core.Pagination.parse(%{"page" => %{"cursor" => "abc", "size" => "30"}})
      %{cursor: "abc", size: 30}
      
      iex> Core.Pagination.parse(%{})
      %{cursor: nil, size: 20}
  """
  @spec parse(params(), options()) :: map()
  def parse(params, opts \\ []) do
    page_params = extract_page_params(params)
    
    default_size = Keyword.get(opts, :default_size, @default_size)
    max_size = Keyword.get(opts, :max_size, @max_size)
    
    %{
      cursor: Map.get(page_params, "cursor"),
      size: parse_size(Map.get(page_params, "size"), default_size, max_size)
    }
  end
  
  @doc """
  Offset方式のページネーション情報を解析する。
  
  ## 例
  
      iex> Core.Pagination.parse_offset(%{"page" => %{"number" => "2", "size" => "20"}})
      %{page: 2, size: 20}
  """
  @spec parse_offset(params(), options()) :: map()
  def parse_offset(params, opts \\ []) do
    page_params = extract_page_params(params)
    
    default_size = Keyword.get(opts, :default_size, @default_size)
    max_size = Keyword.get(opts, :max_size, @max_size)
    
    %{
      page: parse_page_number(Map.get(page_params, "number")),
      size: parse_size(Map.get(page_params, "size"), default_size, max_size)
    }
  end
  
  @doc """
  Cursor方式でクエリにページネーションを適用する。
  
  ## 例
  
      query
      |> Core.Pagination.paginate(%{cursor: "eyJpZCI6MTIzfQ==", size: 20})
      |> Repo.all()
  """
  @spec paginate(query(), map(), options()) :: {:ok, {list(), meta()}} | {:error, term()}
  def paginate(query, %{cursor: cursor, size: size}, opts \\ []) do
    order_field = Keyword.get(opts, :order_field, :id)
    order_direction = Keyword.get(opts, :order_direction, :asc)
    
    query_with_cursor =
      case decode_cursor(cursor) do
        nil ->
          query
        
        {:ok, cursor_value} ->
          apply_cursor(query, cursor_value, order_field, order_direction)
        
        {:error, _} ->
          query
      end
    
    # 1件多く取得してhas_moreを判定
    results = 
      query_with_cursor
      |> order_by([q], [{^order_direction, field(q, ^order_field)}])
      |> limit(^(size + 1))
      |> Repo.all()
    
    {items, has_more} =
      case length(results) do
        len when len > size ->
          {Enum.take(results, size), true}
        _ ->
          {results, false}
      end
    
    next_cursor =
      if has_more do
        last_item = List.last(items)
        encode_cursor(Map.get(last_item, order_field))
      else
        nil
      end
    
    meta = %{
      has_more: has_more,
      next_cursor: next_cursor,
      size: size
    }
    
    {:ok, {items, meta}}
  rescue
    e -> {:error, e}
  end
  
  @doc """
  Offset方式でクエリにページネーションを適用する。
  
  ## 例
  
      query
      |> Core.Pagination.paginate_offset(%{page: 2, size: 20})
  """
  @spec paginate_offset(query(), map(), options()) :: {:ok, {list(), meta()}} | {:error, term()}
  def paginate_offset(query, %{page: page, size: size}, opts \\ []) do
    include_total = Keyword.get(opts, :include_total, false)
    
    offset = (page - 1) * size
    
    # 結果を取得
    results =
      query
      |> limit(^size)
      |> offset(^offset)
      |> Repo.all()
    
    # メタデータ構築
    meta = %{
      page: page,
      size: size,
      count: length(results)
    }
    
    # 必要に応じて総件数を取得
    meta_with_total =
      if include_total do
        total = Repo.aggregate(query, :count, :id)
        total_pages = div(total + size - 1, size)
        
        meta
        |> Map.put(:total, total)
        |> Map.put(:total_pages, total_pages)
        |> Map.put(:has_next, page < total_pages)
        |> Map.put(:has_prev, page > 1)
      else
        meta
      end
    
    {:ok, {results, meta_with_total}}
  rescue
    e -> {:error, e}
  end
  
  @doc """
  カーソルをエンコードする。
  
  ## 例
  
      iex> Core.Pagination.encode_cursor(%{id: 123, created_at: ~N[2025-01-01 00:00:00]})
      "eyJpZCI6MTIzLCJjcmVhdGVkX2F0IjoiMjAyNS0wMS0wMVQwMDowMDowMCJ9"
  """
  @spec encode_cursor(any()) :: String.t()
  def encode_cursor(nil), do: nil
  def encode_cursor(value) when is_map(value) do
    value
    |> Jason.encode!()
    |> Base.url_encode64(padding: false)
  end
  def encode_cursor(value) do
    %{value: value}
    |> Jason.encode!()
    |> Base.url_encode64(padding: false)
  end
  
  @doc """
  カーソルをデコードする。
  
  ## 例
  
      iex> Core.Pagination.decode_cursor("eyJpZCI6MTIzfQ")
      {:ok, %{"id" => 123}}
  """
  @spec decode_cursor(cursor()) :: {:ok, any()} | {:error, :invalid_cursor} | nil
  def decode_cursor(nil), do: nil
  def decode_cursor(""), do: nil
  def decode_cursor(cursor) when is_binary(cursor) do
    with {:ok, decoded} <- Base.url_decode64(cursor, padding: false),
         {:ok, value} <- Jason.decode(decoded) do
      {:ok, value}
    else
      _ -> {:error, :invalid_cursor}
    end
  end
  def decode_cursor(_), do: {:error, :invalid_cursor}
  
  # ヘルパー関数
  
  defp extract_page_params(params) do
    case Map.get(params, "page") do
      page_params when is_map(page_params) ->
        page_params
      
      _ ->
        # page[cursor] や page[size] 形式を処理
        params
        |> Enum.filter(fn {key, _} -> String.starts_with?(key, "page[") end)
        |> Enum.map(fn {key, value} ->
          field = key
          |> String.replace_prefix("page[", "")
          |> String.replace_suffix("]", "")
          
          {field, value}
        end)
        |> Map.new()
    end
  end
  
  defp parse_size(nil, default, _max), do: default
  defp parse_size("", default, _max), do: default
  defp parse_size(size, _default, max) when is_binary(size) do
    case Integer.parse(size) do
      {value, _} -> min(max(value, @min_size), max)
      _ -> @default_size
    end
  end
  defp parse_size(size, _default, max) when is_integer(size) do
    min(max(size, @min_size), max)
  end
  defp parse_size(_, default, _), do: default
  
  defp parse_page_number(nil), do: 1
  defp parse_page_number(""), do: 1
  defp parse_page_number(page) when is_binary(page) do
    case Integer.parse(page) do
      {value, _} when value > 0 -> value
      _ -> 1
    end
  end
  defp parse_page_number(page) when is_integer(page) and page > 0, do: page
  defp parse_page_number(_), do: 1
  
  defp apply_cursor(query, cursor_value, order_field, :asc) do
    value = extract_cursor_field_value(cursor_value, order_field)
    from(q in query, where: field(q, ^order_field) > ^value)
  end
  
  defp apply_cursor(query, cursor_value, order_field, :desc) do
    value = extract_cursor_field_value(cursor_value, order_field)
    from(q in query, where: field(q, ^order_field) < ^value)
  end
  
  defp extract_cursor_field_value(cursor_value, field) when is_map(cursor_value) do
    field_str = to_string(field)
    Map.get(cursor_value, field_str) || Map.get(cursor_value, "value")
  end
  defp extract_cursor_field_value(cursor_value, _field) do
    cursor_value
  end
  
  @doc """
  メタデータを結合する。
  複数のページネーション結果を統合する際に使用。
  
  ## 例
  
      iex> Core.Pagination.merge_meta(
      ...>   %{has_more: true, size: 20},
      ...>   %{total: 100, page: 1}
      ...> )
      %{has_more: true, size: 20, total: 100, page: 1}
  """
  @spec merge_meta(meta(), meta()) :: meta()
  def merge_meta(meta1, meta2) do
    Map.merge(meta1, meta2)
  end
  
  @doc """
  無限スクロール用のメタデータを構築する。
  
  ## 例
  
      Core.Pagination.infinite_scroll_meta(items, %{size: 20})
  """
  @spec infinite_scroll_meta(list(), map()) :: meta()
  def infinite_scroll_meta(items, %{size: size} = _params) do
    %{
      count: length(items),
      has_more: length(items) == size,
      size: size
    }
  end
  
  @doc """
  ページネーション情報をHTTPヘッダー用に変換する。
  
  ## 例
  
      iex> Core.Pagination.to_headers(%{page: 2, total_pages: 10, total: 200})
      [
        {"X-Page", "2"},
        {"X-Total-Pages", "10"},
        {"X-Total", "200"}
      ]
  """
  @spec to_headers(meta()) :: list({String.t(), String.t()})
  def to_headers(meta) do
    meta
    |> Enum.map(fn
      {:page, v} -> {"X-Page", to_string(v)}
      {:total_pages, v} -> {"X-Total-Pages", to_string(v)}
      {:total, v} -> {"X-Total", to_string(v)}
      {:size, v} -> {"X-Per-Page", to_string(v)}
      {:has_next, true} -> {"X-Has-Next", "true"}
      {:has_prev, true} -> {"X-Has-Prev", "true"}
      _ -> nil
    end)
    |> Enum.reject(&is_nil/1)
  end
  
  @doc """
  Link ヘッダーを構築する（RFC 5988）。
  
  ## 例
  
      Core.Pagination.build_link_header(
        "/api/projects",
        %{page: 2, total_pages: 5}
      )
  """
  @spec build_link_header(String.t(), meta()) :: String.t()
  def build_link_header(base_url, %{page: page, total_pages: total_pages}) do
    links = []
    
    links =
      if page > 1 do
        [build_link(base_url, 1, "first") | links]
      else
        links
      end
    
    links =
      if page > 1 do
        [build_link(base_url, page - 1, "prev") | links]
      else
        links
      end
    
    links =
      if page < total_pages do
        [build_link(base_url, page + 1, "next") | links]
      else
        links
      end
    
    links =
      if page < total_pages do
        [build_link(base_url, total_pages, "last") | links]
      else
        links
      end
    
    Enum.join(Enum.reverse(links), ", ")
  end
  def build_link_header(_, _), do: ""
  
  defp build_link(base_url, page, rel) do
    "<#{base_url}?page=#{page}>; rel=\"#{rel}\""
  end
end
