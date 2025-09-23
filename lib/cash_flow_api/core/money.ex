defmodule CashFlowApi.Core.Money do
  @moduledoc """
  金額処理のための純粋関数群。
  
  Decimal精度保持、文字列変換、計算ヘルパー、
  バリデーション機能を提供。
  
  ## 使用例
  
      iex> Core.Money.parse("1,234.56")
      {:ok, #Decimal<1234.56>}
      
      iex> amount |> Core.Money.format(:jpy)
      "¥1,234"
      
      iex> Core.Money.add(amount1, amount2)
      #Decimal<2468.12>
  """
  
  # Decimalモジュールをalias（importしないことで名前衝突を回避）
  alias Decimal
  
  @type money :: Decimal.t() | number() | String.t()
  @type currency :: :jpy | :usd | :eur | atom()
  @type options :: keyword()
  
  # 通貨設定
  @currencies %{
    jpy: %{symbol: "¥", precision: 0, separator: ",", delimiter: ","},
    usd: %{symbol: "$", precision: 2, separator: ".", delimiter: ","},
    eur: %{symbol: "€", precision: 2, separator: ",", delimiter: "."}
  }
  
  @default_currency :jpy
  @default_precision 2
  
  @doc """
  文字列やnumberをDecimalに変換する。
  
  ## 例
  
      iex> Core.Money.parse("1,234.56")
      {:ok, #Decimal<1234.56>}
      
      iex> Core.Money.parse(1234.56)
      {:ok, #Decimal<1234.56>}
      
      iex> Core.Money.parse("invalid")
      {:error, :invalid_format}
  """
  @spec parse(money()) :: {:ok, Decimal.t()} | {:error, :invalid_format}
  def parse(value) when is_number(value) do
    {:ok, Decimal.new(value)}
  end
  def parse(%Decimal{} = value) do
    {:ok, value}
  end
  def parse(value) when is_binary(value) do
    cleaned = value
    |> String.replace(",", "")
    |> String.replace(" ", "")
    |> String.replace("¥", "")
    |> String.replace("$", "")
    |> String.replace("€", "")
    |> String.trim()
    
    case Decimal.parse(cleaned) do
      {decimal, ""} -> {:ok, decimal}
      _ -> {:error, :invalid_format}
    end
  rescue
    _ -> {:error, :invalid_format}
  end
  def parse(nil), do: {:ok, Decimal.new(0)}
  def parse(_), do: {:error, :invalid_format}
  
  @doc """
  Decimalを文字列に変換（APIレスポンス用）。
  
  ## 例
  
      iex> Core.Money.to_string(Decimal.new("1234.56"))
      "1234.56"
      
      iex> Core.Money.to_string(Decimal.new("1234.00"))
      "1234.00"
  """
  @spec to_string(Decimal.t() | nil, options()) :: String.t()
  def to_string(value, opts \\ [])
  def to_string(nil, _opts), do: "0"
  def to_string(%Decimal{} = value, opts) do
    precision = Keyword.get(opts, :precision, @default_precision)
    
    value
    |> Decimal.round(precision)
    |> Decimal.to_string(:normal)
  end
  
  @doc """
  金額をフォーマットする（表示用）。
  
  ## 例
  
      iex> Core.Money.format(Decimal.new("1234.56"), :jpy)
      "¥1,235"
      
      iex> Core.Money.format(Decimal.new("1234.56"), :usd)
      "$1,234.56"
  """
  @spec format(money(), currency()) :: String.t()
  def format(value, currency \\ @default_currency) do
    with {:ok, decimal} <- ensure_decimal(value),
         currency_config <- get_currency_config(currency) do
      
      rounded = Decimal.round(decimal, currency_config.precision)
      number_str = Decimal.to_string(rounded, :normal)
      
      # 整数部と小数部を分離
      {integer_part, decimal_part} = split_number(number_str)
      
      # 千位区切りを追加
      formatted_integer = add_thousands_separator(integer_part, currency_config.delimiter)
      
      # 小数部がある場合は結合
      formatted =
        if currency_config.precision > 0 && decimal_part != "" do
          "#{formatted_integer}#{currency_config.separator}#{decimal_part}"
        else
          formatted_integer
        end
      
      # 通貨記号を追加
      "#{currency_config.symbol}#{formatted}"
    else
      _ -> "0"
    end
  end
  
  @doc """
  加算を行う。
  
  ## 例
  
      iex> Core.Money.add(Decimal.new("100"), Decimal.new("50.5"))
      #Decimal<150.5>
  """
  @spec add(money(), money()) :: Decimal.t()
  def add(a, b) do
    with {:ok, decimal_a} <- ensure_decimal(a),
         {:ok, decimal_b} <- ensure_decimal(b) do
      Decimal.add(decimal_a, decimal_b)
    else
      _ -> Decimal.new(0)
    end
  end
  
  @doc """
  減算を行う。
  
  ## 例
  
      iex> Core.Money.subtract(Decimal.new("100"), Decimal.new("30"))
      #Decimal<70>
  """
  @spec subtract(money(), money()) :: Decimal.t()
  def subtract(a, b) do
    with {:ok, decimal_a} <- ensure_decimal(a),
         {:ok, decimal_b} <- ensure_decimal(b) do
      Decimal.sub(decimal_a, decimal_b)
    else
      _ -> Decimal.new(0)
    end
  end
  
  @doc """
  乗算を行う。
  
  ## 例
  
      iex> Core.Money.multiply(Decimal.new("100"), 1.5)
      #Decimal<150>
  """
  @spec multiply(money(), money()) :: Decimal.t()
  def multiply(a, b) do
    with {:ok, decimal_a} <- ensure_decimal(a),
         {:ok, decimal_b} <- ensure_decimal(b) do
      Decimal.mult(decimal_a, decimal_b)
    else
      _ -> Decimal.new(0)
    end
  end
  
  @doc """
  除算を行う。
  
  ## 例
  
      iex> Core.Money.divide(Decimal.new("100"), 4)
      {:ok, #Decimal<25>}
      
      iex> Core.Money.divide(Decimal.new("100"), 0)
      {:error, :division_by_zero}
  """
  @spec divide(money(), money()) :: {:ok, Decimal.t()} | {:error, :division_by_zero}
  def divide(a, b) do
    with {:ok, decimal_a} <- ensure_decimal(a),
         {:ok, decimal_b} <- ensure_decimal(b) do
      if Decimal.equal?(decimal_b, Decimal.new(0)) do
        {:error, :division_by_zero}
      else
        {:ok, Decimal.div(decimal_a, decimal_b)}
      end
    else
      _ -> {:error, :invalid_input}
    end
  end
  
  @doc """
  パーセンテージを計算する。
  
  ## 例
  
      iex> Core.Money.percentage(Decimal.new("1000"), 10)
      #Decimal<100>
  """
  @spec percentage(money(), number()) :: Decimal.t()
  def percentage(amount, percent) do
    with {:ok, decimal_amount} <- ensure_decimal(amount) do
      decimal_amount
      |> Decimal.mult(Decimal.new(percent))
      |> Decimal.div(Decimal.new(100))
    else
      _ -> Decimal.new(0)
    end
  end
  
  @doc """
  金額のバリデーション。
  
  ## 例
  
      iex> Core.Money.validate(Decimal.new("100"), min: 0, max: 1000)
      :ok
      
      iex> Core.Money.validate(Decimal.new("-100"), min: 0)
      {:error, "must be greater than or equal to 0"}
  """
  @spec validate(money(), options()) :: :ok | {:error, String.t()}
  def validate(value, opts \\ []) do
    with {:ok, decimal} <- ensure_decimal(value) do
      cond do
        min = opts[:min] ->
          if Decimal.lt?(decimal, Decimal.new(min)) do
            {:error, "must be greater than or equal to #{min}"}
          else
            validate(decimal, Keyword.delete(opts, :min))
          end
        
        max = opts[:max] ->
          if Decimal.gt?(decimal, Decimal.new(max)) do
            {:error, "must be less than or equal to #{max}"}
          else
            validate(decimal, Keyword.delete(opts, :max))
          end
        
        true ->
          :ok
      end
    else
      _ -> {:error, "invalid money format"}
    end
  end
  
  @doc """
  金額が正の値かチェック。
  
  ## 例
  
      iex> Core.Money.positive?(Decimal.new("100"))
      true
      
      iex> Core.Money.positive?(Decimal.new("-100"))
      false
  """
  @spec positive?(money()) :: boolean()
  def positive?(value) do
    with {:ok, decimal} <- ensure_decimal(value) do
      Decimal.gt?(decimal, Decimal.new(0))
    else
      _ -> false
    end
  end
  
  @doc """
  金額がゼロかチェック。
  
  ## 例
  
      iex> Core.Money.zero?(Decimal.new("0.00"))
      true
  """
  @spec zero?(money()) :: boolean()
  def zero?(value) do
    with {:ok, decimal} <- ensure_decimal(value) do
      Decimal.equal?(decimal, Decimal.new(0))
    else
      _ -> false
    end
  end
  
  @doc """
  金額のリストを合計する。
  
  ## 例
  
      iex> Core.Money.sum([Decimal.new("100"), Decimal.new("200"), Decimal.new("300")])
      #Decimal<600>
  """
  @spec sum(list(money())) :: Decimal.t()
  def sum(amounts) when is_list(amounts) do
    amounts
    |> Enum.reduce(Decimal.new(0), fn amount, acc ->
      add(acc, amount)
    end)
  end
  def sum(_), do: Decimal.new(0)
  
  @doc """
  金額を丸める。
  
  ## 例
  
      iex> Core.Money.round(Decimal.new("123.456"), 2)
      #Decimal<123.46>
      
      iex> Core.Money.round(Decimal.new("123.456"), 0)
      #Decimal<123>
  """
  @spec round(money(), non_neg_integer()) :: Decimal.t()
  def round(value, precision \\ @default_precision) do
    with {:ok, decimal} <- ensure_decimal(value) do
      Decimal.round(decimal, precision)
    else
      _ -> Decimal.new(0)
    end
  end
  
  @doc """
  比較関数。
  
  ## 例
  
      iex> Core.Money.compare(Decimal.new("100"), Decimal.new("200"))
      :lt
      
      iex> Core.Money.compare(Decimal.new("100"), Decimal.new("100"))
      :eq
  """
  @spec compare(money(), money()) :: :lt | :eq | :gt | :error
  def compare(a, b) do
    with {:ok, decimal_a} <- ensure_decimal(a),
         {:ok, decimal_b} <- ensure_decimal(b) do
      Decimal.compare(decimal_a, decimal_b)
    else
      _ -> :error
    end
  end
  
  @doc """
  最大値を取得。
  
  ## 例
  
      iex> Core.Money.max([Decimal.new("100"), Decimal.new("200"), Decimal.new("50")])
      #Decimal<200>
  """
  @spec max(list(money())) :: Decimal.t() | nil
  def max([]), do: nil
  def max(amounts) when is_list(amounts) do
    amounts
    |> Enum.map(fn amount ->
      case ensure_decimal(amount) do
        {:ok, decimal} -> decimal
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> nil
      decimals -> Enum.max_by(decimals, &Decimal.to_float/1)
    end
  end
  
  @doc """
  最小値を取得。
  
  ## 例
  
      iex> Core.Money.min([Decimal.new("100"), Decimal.new("200"), Decimal.new("50")])
      #Decimal<50>
  """
  @spec min(list(money())) :: Decimal.t() | nil
  def min([]), do: nil
  def min(amounts) when is_list(amounts) do
    amounts
    |> Enum.map(fn amount ->
      case ensure_decimal(amount) do
        {:ok, decimal} -> decimal
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> nil
      decimals -> Enum.min_by(decimals, &Decimal.to_float/1)
    end
  end
  
  @doc """
  平均値を計算。
  
  ## 例
  
      iex> Core.Money.average([Decimal.new("100"), Decimal.new("200"), Decimal.new("300")])
      #Decimal<200>
  """
  @spec average(list(money())) :: Decimal.t() | nil
  def average([]), do: nil
  def average(amounts) when is_list(amounts) do
    valid_amounts = 
      amounts
      |> Enum.map(fn amount ->
        case ensure_decimal(amount) do
          {:ok, decimal} -> decimal
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
    
    case valid_amounts do
      [] -> nil
      decimals ->
        total = sum(decimals)
        case divide(total, length(decimals)) do
          {:ok, avg} -> avg
          _ -> nil
        end
    end
  end
  
  # ヘルパー関数
  
  defp ensure_decimal(%Decimal{} = value), do: {:ok, value}
  defp ensure_decimal(value) when is_number(value), do: {:ok, Decimal.new(value)}
  defp ensure_decimal(value) when is_binary(value), do: parse(value)
  defp ensure_decimal(nil), do: {:ok, Decimal.new(0)}
  defp ensure_decimal(_), do: {:error, :invalid_format}
  
  defp get_currency_config(currency) do
    Map.get(@currencies, currency, Map.get(@currencies, @default_currency))
  end
  
  defp split_number(number_str) do
    case String.split(number_str, ".") do
      [integer] -> {integer, ""}
      [integer, decimal] -> {integer, decimal}
    end
  end
  
  defp add_thousands_separator(number_str, separator) do
    number_str
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.reverse/1)
    |> Enum.reverse()
    |> Enum.join(separator)
  end
end
