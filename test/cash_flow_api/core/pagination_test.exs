defmodule CashFlowApi.Core.PaginationTest do
  use ExUnit.Case, async: true
  
  alias CashFlowApi.Core.Pagination
  
  describe "parse/2 (Cursor方式)" do
    test "cursorとsizeを解析" do
      params = %{"page" => %{"cursor" => "abc123", "size" => "30"}}
      result = Pagination.parse(params)
      
      assert %{cursor: "abc123", size: 30} == result
    end
    
    test "デフォルト値を適用" do
      result = Pagination.parse(%{})
      
      assert %{cursor: nil, size: 20} == result
    end
    
    test "最大サイズを超えた場合は制限" do
      params = %{"page" => %{"size" => "200"}}
      result = Pagination.parse(params)
      
      assert %{cursor: nil, size: 100} == result
    end
    
    test "最小サイズを下回った場合は補正" do
      params = %{"page" => %{"size" => "0"}}
      result = Pagination.parse(params)
      
      assert %{cursor: nil, size: 1} == result
    end
    
    test "page[cursor]形式を解析" do
      params = %{
        "page[cursor]" => "xyz789",
        "page[size]" => "25"
      }
      result = Pagination.parse(params)
      
      assert %{cursor: "xyz789", size: 25} == result
    end
  end
  
  describe "parse_offset/2 (Offset方式)" do
    test "pageとsizeを解析" do
      params = %{"page" => %{"number" => "2", "size" => "30"}}
      result = Pagination.parse_offset(params)
      
      assert %{page: 2, size: 30} == result
    end
    
    test "デフォルト値を適用" do
      result = Pagination.parse_offset(%{})
      
      assert %{page: 1, size: 20} == result
    end
    
    test "不正なページ番号は1に補正" do
      params = %{"page" => %{"number" => "0"}}
      result = Pagination.parse_offset(params)
      
      assert %{page: 1, size: 20} == result
      
      params2 = %{"page" => %{"number" => "-1"}}
      result2 = Pagination.parse_offset(params2)
      
      assert %{page: 1, size: 20} == result2
    end
    
    test "文字列以外の入力を処理" do
      params = %{"page" => %{"number" => 3, "size" => 15}}
      result = Pagination.parse_offset(params)
      
      assert %{page: 3, size: 15} == result
    end
  end
  
  describe "encode_cursor/1" do
    test "値をBase64エンコード" do
      cursor = Pagination.encode_cursor(%{id: 123, created_at: "2025-01-01"})
      
      assert is_binary(cursor)
      # デコードして確認
      {:ok, decoded} = Pagination.decode_cursor(cursor)
      assert %{"id" => 123, "created_at" => "2025-01-01"} == decoded
    end
    
    test "単純な値もエンコード" do
      cursor = Pagination.encode_cursor(123)
      
      assert is_binary(cursor)
      {:ok, decoded} = Pagination.decode_cursor(cursor)
      assert %{"value" => 123} == decoded
    end
    
    test "nilはnilを返す" do
      assert nil == Pagination.encode_cursor(nil)
    end
  end
  
  describe "decode_cursor/1" do
    test "有効なカーソルをデコード" do
      original = %{id: 456}
      cursor = Pagination.encode_cursor(original)
      
      assert {:ok, %{"id" => 456}} == Pagination.decode_cursor(cursor)
    end
    
    test "無効なカーソルはエラー" do
      assert {:error, :invalid_cursor} == Pagination.decode_cursor("invalid!!")
    end
    
    test "nil や 空文字列はnilを返す" do
      assert nil == Pagination.decode_cursor(nil)
      assert nil == Pagination.decode_cursor("")
    end
  end
  
  describe "merge_meta/2" do
    test "メタデータをマージ" do
      meta1 = %{has_more: true, size: 20}
      meta2 = %{total: 100, page: 2}
      
      result = Pagination.merge_meta(meta1, meta2)
      
      assert %{has_more: true, size: 20, total: 100, page: 2} == result
    end
    
    test "後のメタデータが優先" do
      meta1 = %{size: 20}
      meta2 = %{size: 30}
      
      result = Pagination.merge_meta(meta1, meta2)
      
      assert %{size: 30} == result
    end
  end
  
  describe "infinite_scroll_meta/2" do
    test "無限スクロール用メタデータを生成" do
      items = [1, 2, 3, 4, 5]
      params = %{size: 5}
      
      result = Pagination.infinite_scroll_meta(items, params)
      
      assert %{count: 5, has_more: true, size: 5} == result
    end
    
    test "アイテム数がサイズ未満の場合はhas_moreがfalse" do
      items = [1, 2, 3]
      params = %{size: 5}
      
      result = Pagination.infinite_scroll_meta(items, params)
      
      assert %{count: 3, has_more: false, size: 5} == result
    end
  end
  
  describe "to_headers/1" do
    test "メタデータをHTTPヘッダーに変換" do
      meta = %{
        page: 2,
        total_pages: 10,
        total: 200,
        size: 20,
        has_next: true,
        has_prev: true
      }
      
      headers = Pagination.to_headers(meta)
      
      assert Enum.member?(headers, {"X-Page", "2"})
      assert Enum.member?(headers, {"X-Total-Pages", "10"})
      assert Enum.member?(headers, {"X-Total", "200"})
      assert Enum.member?(headers, {"X-Per-Page", "20"})
      assert Enum.member?(headers, {"X-Has-Next", "true"})
      assert Enum.member?(headers, {"X-Has-Prev", "true"})
    end
    
    test "関係ないフィールドは無視" do
      meta = %{other: "value", custom: 123}
      headers = Pagination.to_headers(meta)
      
      assert [] == headers
    end
  end
  
  describe "build_link_header/2" do
    test "Linkヘッダーを構築" do
      link = Pagination.build_link_header("/api/projects", %{page: 3, total_pages: 5})
      
      assert String.contains?(link, ~s(<#"/api/projects?page=1">; rel="first"))
      assert String.contains?(link, ~s(<#"/api/projects?page=2">; rel="prev"))
      assert String.contains?(link, ~s(<#"/api/projects?page=4">; rel="next"))
      assert String.contains?(link, ~s(<#"/api/projects?page=5">; rel="last"))
    end
    
    test "最初のページでは prev と first がない" do
      link = Pagination.build_link_header("/api/projects", %{page: 1, total_pages: 5})
      
      refute String.contains?(link, ~s(rel="first"))
      refute String.contains?(link, ~s(rel="prev"))
      assert String.contains?(link, ~s(rel="next"))
      assert String.contains?(link, ~s(rel="last"))
    end
    
    test "最後のページでは next と last がない" do
      link = Pagination.build_link_header("/api/projects", %{page: 5, total_pages: 5})
      
      assert String.contains?(link, ~s(rel="first"))
      assert String.contains?(link, ~s(rel="prev"))
      refute String.contains?(link, ~s(rel="next"))
      refute String.contains?(link, ~s(rel="last"))
    end
  end
end
