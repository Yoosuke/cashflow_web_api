defmodule CashFlowApi.Core.SortTest do
  use ExUnit.Case, async: true
  
  alias CashFlowApi.Core.Sort
  
  describe "parse/2" do
    test "ソート文字列を解析" do
      params = %{"sort" => "-created_at,name"}
      result = Sort.parse(params)
      
      assert [{:created_at, :desc}, {:name, :asc}] == result
    end
    
    test "プラス記号を昇順として解析" do
      params = %{"sort" => "+created_at"}
      result = Sort.parse(params)
      
      assert [{:created_at, :asc}] == result
    end
    
    test "記号なしはデフォルトで昇順" do
      params = %{"sort" => "name"}
      result = Sort.parse(params)
      
      assert [{:name, :asc}] == result
    end
    
    test "複数フィールドをカンマ区切りで解析" do
      params = %{"sort" => "status,-amount,+created_at"}
      result = Sort.parse(params)
      
      assert [
        {:status, :asc},
        {:amount, :desc},
        {:created_at, :asc}
      ] == result
    end
    
    test "デフォルトソートを適用" do
      result = Sort.parse(%{}, default: "-created_at")
      
      assert [{:created_at, :desc}] == result
    end
    
    test "空のソートパラメータ" do
      assert [] == Sort.parse(%{"sort" => ""})
    end
    
    test "不正な入力に対して空リストを返す" do
      assert [] == Sort.parse(%{"sort" => 123})
      assert [] == Sort.parse(nil)
    end
  end
  
  describe "parse_sort_string/1" do
    test "ソート文字列の詳細な解析" do
      assert [{:created_at, :desc}] == Sort.parse_sort_string("-created_at")
      assert [{:name, :asc}] == Sort.parse_sort_string("name")
      assert [] == Sort.parse_sort_string("")
    end
    
    test "空白を除去" do
      assert [{:name, :asc}] == Sort.parse_sort_string(" name ")
      assert [{:status, :desc}] == Sort.parse_sort_string("- status")
    end
    
    test "無効なフィールドをスキップ" do
      assert [] == Sort.parse_sort_string("-")
      assert [] == Sort.parse_sort_string("+")
    end
  end
  
  describe "sanitize_sort_fields/2" do
    test "許可されたフィールドのみ残す" do
      sort_fields = [{:status, :asc}, {:unknown, :desc}, {:name, :asc}]
      result = Sort.sanitize_sort_fields(sort_fields, [:status, :name])
      
      assert [{:status, :asc}, {:name, :asc}] == result
    end
    
    test "許可リストが空の場合は全て通す" do
      sort_fields = [{:any, :asc}]
      result = Sort.sanitize_sort_fields(sort_fields, [])
      
      assert sort_fields == result
    end
  end
  
  describe "resolve_aliases/2" do
    test "エイリアスを解決" do
      sort_fields = [{:date, :desc}, {:name, :asc}]
      aliases = %{date: :created_at}
      
      result = Sort.resolve_aliases(sort_fields, aliases)
      
      assert [{:created_at, :desc}, {:name, :asc}] == result
    end
    
    test "エイリアスがない場合はそのまま" do
      sort_fields = [{:name, :asc}]
      
      assert sort_fields == Sort.resolve_aliases(sort_fields, %{})
    end
  end
  
  describe "combine/1" do
    test "複数のソートリストを結合" do
      result = Sort.combine([
        [{:status, :asc}],
        [{:created_at, :desc}, {:name, :asc}]
      ])
      
      assert [{:status, :asc}, {:created_at, :desc}, {:name, :asc}] == result
    end
    
    test "重複するフィールドは最初のものを優先" do
      result = Sort.combine([
        [{:status, :asc}],
        [{:status, :desc}]
      ])
      
      assert [{:status, :asc}] == result
    end
  end
  
  describe "reverse/1" do
    test "ソート順を逆転" do
      sort_fields = [{:created_at, :desc}, {:name, :asc}]
      result = Sort.reverse(sort_fields)
      
      assert [{:created_at, :asc}, {:name, :desc}] == result
    end
  end
  
  describe "to_string/1" do
    test "ソートフィールドを文字列に変換" do
      sort_fields = [{:created_at, :desc}, {:name, :asc}, {:amount, :desc}]
      result = Sort.to_string(sort_fields)
      
      assert "-created_at,name,-amount" == result
    end
    
    test "空リストは空文字列" do
      assert "" == Sort.to_string([])
    end
  end
  
  describe "default/2" do
    test "デフォルトソート条件を構築" do
      assert [{:created_at, :desc}] == Sort.default(:created_at, :desc)
      assert [{:name, :asc}] == Sort.default(:name, :asc)
    end
    
    test "デフォルト方向はdesc" do
      assert [{:updated_at, :desc}] == Sort.default(:updated_at)
    end
  end
end
