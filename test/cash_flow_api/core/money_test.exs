defmodule CashFlowApi.Core.MoneyTest do
  use ExUnit.Case, async: true
  
  alias CashFlowApi.Core.Money
  alias Decimal
  
  describe "parse/1" do
    test "数値をDecimalに変換" do
      assert {:ok, %Decimal{} = d} = Money.parse(1234.56)
      assert Decimal.equal?(d, Decimal.new("1234.56"))
    end
    
    test "文字列をDecimalに変換" do
      assert {:ok, %Decimal{} = d} = Money.parse("1234.56")
      assert Decimal.equal?(d, Decimal.new("1234.56"))
    end
    
    test "カンマ区切りの文字列を処理" do
      assert {:ok, %Decimal{} = d} = Money.parse("1,234.56")
      assert Decimal.equal?(d, Decimal.new("1234.56"))
    end
    
    test "通貨記号を除去" do
      assert {:ok, d1} = Money.parse("¥1,234")
      assert Decimal.equal?(d1, Decimal.new("1234"))
      
      assert {:ok, d2} = Money.parse("$1,234.56")
      assert Decimal.equal?(d2, Decimal.new("1234.56"))
      
      assert {:ok, d3} = Money.parse("€1,234.56")
      assert Decimal.equal?(d3, Decimal.new("1234.56"))
    end
    
    test "Decimalはそのまま返す" do
      decimal = Decimal.new("123.45")
      assert {:ok, ^decimal} = Money.parse(decimal)
    end
    
    test "nilは0として扱う" do
      assert {:ok, d} = Money.parse(nil)
      assert Decimal.equal?(d, Decimal.new(0))
    end
    
    test "無効な文字列はエラー" do
      assert {:error, :invalid_format} = Money.parse("invalid")
      assert {:error, :invalid_format} = Money.parse("12.34.56")
    end
  end
  
  describe "to_string/2" do
    test "Decimalを文字列に変換" do
      decimal = Decimal.new("1234.56")
      assert "1234.56" == Money.to_string(decimal)
    end
    
    test "精度を指定" do
      decimal = Decimal.new("1234.567")
      assert "1234.57" == Money.to_string(decimal, precision: 2)
      assert "1234.567" == Money.to_string(decimal, precision: 3)
    end
    
    test "nilは0を返す" do
      assert "0" == Money.to_string(nil)
    end
  end
  
  describe "format/2" do
    test "日本円フォーマット" do
      decimal = Decimal.new("1234.56")
      assert "¥1,235" == Money.format(decimal, :jpy)
    end
    
    test "米ドルフォーマット" do
      decimal = Decimal.new("1234.56")
      assert "$1,234.56" == Money.format(decimal, :usd)
    end
    
    test "ユーロフォーマット" do
      decimal = Decimal.new("1234.56")
      assert "€1.234,56" == Money.format(decimal, :eur)
    end
    
    test "千位区切り" do
      decimal = Decimal.new("1234567.89")
      assert "$1,234,567.89" == Money.format(decimal, :usd)
    end
    
    test "文字列や数値も受け付ける" do
      assert "¥1,235" == Money.format("1234.56", :jpy)
      assert "¥1,235" == Money.format(1234.56, :jpy)
    end
  end
  
  describe "add/2" do
    test "2つの金額を加算" do
      a = Decimal.new("100")
      b = Decimal.new("50.5")
      result = Money.add(a, b)
      
      assert Decimal.equal?(result, Decimal.new("150.5"))
    end
    
    test "異なる型も処理" do
      result = Money.add(100, "50.5")
      assert Decimal.equal?(result, Decimal.new("150.5"))
    end
  end
  
  describe "subtract/2" do
    test "減算を実行" do
      a = Decimal.new("100")
      b = Decimal.new("30")
      result = Money.subtract(a, b)
      
      assert Decimal.equal?(result, Decimal.new("70"))
    end
  end
  
  describe "multiply/2" do
    test "乗算を実行" do
      a = Decimal.new("100")
      result = Money.multiply(a, 1.5)
      
      assert Decimal.equal?(result, Decimal.new("150"))
    end
  end
  
  describe "divide/2" do
    test "除算を実行" do
      a = Decimal.new("100")
      {:ok, result} = Money.divide(a, 4)
      
      assert Decimal.equal?(result, Decimal.new("25"))
    end
    
    test "ゼロ除算はエラー" do
      a = Decimal.new("100")
      assert {:error, :division_by_zero} = Money.divide(a, 0)
    end
  end
  
  describe "percentage/2" do
    test "パーセンテージを計算" do
      amount = Decimal.new("1000")
      result = Money.percentage(amount, 10)
      
      assert Decimal.equal?(result, Decimal.new("100"))
    end
  end
  
  describe "validate/2" do
    test "最小値検証" do
      assert :ok == Money.validate(Decimal.new("100"), min: 0)
      assert {:error, _} = Money.validate(Decimal.new("-100"), min: 0)
    end
    
    test "最大値検証" do
      assert :ok == Money.validate(Decimal.new("100"), max: 1000)
      assert {:error, _} = Money.validate(Decimal.new("2000"), max: 1000)
    end
    
    test "範囲検証" do
      assert :ok == Money.validate(Decimal.new("500"), min: 0, max: 1000)
      assert {:error, _} = Money.validate(Decimal.new("-100"), min: 0, max: 1000)
      assert {:error, _} = Money.validate(Decimal.new("2000"), min: 0, max: 1000)
    end
  end
  
  describe "positive?/1" do
    test "正の値判定" do
      assert Money.positive?(Decimal.new("100"))
      refute Money.positive?(Decimal.new("-100"))
      refute Money.positive?(Decimal.new("0"))
    end
  end
  
  describe "zero?/1" do
    test "ゼロ判定" do
      assert Money.zero?(Decimal.new("0"))
      assert Money.zero?(Decimal.new("0.00"))
      refute Money.zero?(Decimal.new("0.01"))
      refute Money.zero?(Decimal.new("100"))
    end
  end
  
  describe "sum/1" do
    test "リストの合計" do
      amounts = [
        Decimal.new("100"),
        Decimal.new("200"),
        Decimal.new("300")
      ]
      result = Money.sum(amounts)
      
      assert Decimal.equal?(result, Decimal.new("600"))
    end
    
    test "異なる型の混在も処理" do
      amounts = [100, "200.50", Decimal.new("299.50")]
      result = Money.sum(amounts)
      
      assert Decimal.equal?(result, Decimal.new("600"))
    end
    
    test "空リストは0" do
      assert Decimal.equal?(Money.sum([]), Decimal.new("0"))
    end
  end
  
  describe "round/2" do
    test "指定精度で丸め" do
      value = Decimal.new("123.456")
      
      assert Decimal.equal?(Money.round(value, 2), Decimal.new("123.46"))
      assert Decimal.equal?(Money.round(value, 1), Decimal.new("123.5"))
      assert Decimal.equal?(Money.round(value, 0), Decimal.new("123"))
    end
  end
  
  describe "compare/2" do
    test "金額比較" do
      assert :lt == Money.compare(Decimal.new("100"), Decimal.new("200"))
      assert :eq == Money.compare(Decimal.new("100"), Decimal.new("100"))
      assert :gt == Money.compare(Decimal.new("200"), Decimal.new("100"))
    end
  end
  
  describe "max/1" do
    test "最大値を取得" do
      amounts = [
        Decimal.new("100"),
        Decimal.new("500"),
        Decimal.new("200")
      ]
      result = Money.max(amounts)
      
      assert Decimal.equal?(result, Decimal.new("500"))
    end
    
    test "空リストはnil" do
      assert nil == Money.max([])
    end
  end
  
  describe "min/1" do
    test "最小値を取得" do
      amounts = [
        Decimal.new("100"),
        Decimal.new("500"),
        Decimal.new("50")
      ]
      result = Money.min(amounts)
      
      assert Decimal.equal?(result, Decimal.new("50"))
    end
    
    test "空リストはnil" do
      assert nil == Money.min([])
    end
  end
  
  describe "average/1" do
    test "平均値を計算" do
      amounts = [
        Decimal.new("100"),
        Decimal.new("200"),
        Decimal.new("300")
      ]
      result = Money.average(amounts)
      
      assert Decimal.equal?(result, Decimal.new("200"))
    end
    
    test "空リストはnil" do
      assert nil == Money.average([])
    end
  end
end
