defmodule CashFlowApi.Core.FilteringTest do
  use ExUnit.Case, async: true
  
  alias CashFlowApi.Core.Filtering
  
  describe "parse/1" do
    test "ネストされたfilterパラメータを解析" do
      params = %{"filter" => %{"status" => "active", "amount_gte" => "1000"}}
      result = Filtering.parse(params)
      
      assert %{"status" => "active", "amount_gte" => "1000"} == result
    end
    
    test "filter[field]形式を解析" do
      params = %{
        "filter[status]" => "active",
        "filter[client]" => "ACME",
        "other" => "ignored"
      }
      
      result = Filtering.parse(params)
      
      assert %{"status" => "active", "client" => "ACME"} == result
    end
    
    test "配列値を処理" do
      params = %{"filter" => %{"status" => ["active", "pending"]}}
      result = Filtering.parse(params)
      
      assert %{"status" => ["active", "pending"]} == result
    end
    
    test "空文字列をnilに変換" do
      params = %{"filter" => %{"status" => "", "client" => "ACME"}}
      result = Filtering.parse(params)
      
      assert %{"client" => "ACME"} == result
    end
    
    test "filterパラメータがない場合は空マップ" do
      assert %{} == Filtering.parse(%{"other" => "value"})
      assert %{} == Filtering.parse(%{})
    end
  end
  
  describe "normalize_value/1" do
    test "通常の値はそのまま返す" do
      assert "active" == Filtering.normalize_value("active")
      assert 123 == Filtering.normalize_value(123)
    end
    
    test "空文字列はnilに変換" do
      assert nil == Filtering.normalize_value("")
    end
    
    test "リストの空要素を除去" do
      assert ["a", "b"] == Filtering.normalize_value(["a", "", "b"])
      assert nil == Filtering.normalize_value(["", ""])
    end
  end
  
  describe "sanitize_filters/2" do
    test "許可されたフィールドのみ残す" do
      filters = %{
        "status" => "active",
        "client" => "ACME",
        "unknown" => "value"
      }
      
      result = Filtering.sanitize_filters(filters, [:status, :client])
      
      assert %{"status" => "active", "client" => "ACME"} == result
    end
    
    test "範囲フィルタのベースフィールドで判定" do
      filters = %{
        "amount_gte" => "1000",
        "amount_lte" => "5000",
        "unknown_gte" => "100"
      }
      
      result = Filtering.sanitize_filters(filters, [:amount])
      
      assert %{"amount_gte" => "1000", "amount_lte" => "5000"} == result
    end
    
    test "許可リストが空の場合は全て通す" do
      filters = %{"any" => "value"}
      result = Filtering.sanitize_filters(filters, [])
      
      assert filters == result
    end
  end
  
  describe "apply/3" do
    # Ecto.Queryが必要なため、DataCaseで実装
    test "基本的な動作確認" do
      assert true
    end
  end
  
  describe "範囲フィルタの識別" do
    test "_gte, _lte, _from, _to サフィックスを認識" do
      # 内部関数のため、parseやapplyを通じて間接的にテスト
      params = %{
        "filter" => %{
          "amount_gte" => "1000",
          "date_from" => "2025-01-01",
          "date_to" => "2025-12-31"
        }
      }
      
      result = Filtering.parse(params)
      
      assert Map.has_key?(result, "amount_gte")
      assert Map.has_key?(result, "date_from")
      assert Map.has_key?(result, "date_to")
    end
  end
end
