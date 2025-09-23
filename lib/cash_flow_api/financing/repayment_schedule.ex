defmodule CashFlowApi.Financing.RepaymentSchedule do
  @moduledoc """
  返済スケジュール計算モジュール。
  
  ローンタイプの資金調達に対して、元利均等返済の
  スケジュールを計算します。
  """

  alias Decimal

  @type schedule_item :: %{
          period: integer(),
          date: Date.t(),
          payment: Decimal.t(),
          principal: Decimal.t(),
          interest: Decimal.t(),
          balance: Decimal.t()
        }

  @type schedule :: [schedule_item()]

  @doc """
  返済スケジュールを計算する。

  ## Parameters
  - `principal` - 元金
  - `annual_rate` - 年利率（%）
  - `months` - 返済期間（月数）
  - `start_date` - 返済開始日

  ## Examples

      iex> calculate(Decimal.new("1000000"), Decimal.new("3.5"), 12, ~D[2025-10-01])
      {:ok, [
        %{period: 1, date: ~D[2025-10-01], payment: #Decimal<85151.66>, ...},
        ...
      ]}

  """
  @spec calculate(Decimal.t(), Decimal.t(), integer(), Date.t()) :: 
    {:ok, schedule()} | {:error, term()}
  def calculate(principal, annual_rate, months, start_date) 
      when is_integer(months) and months > 0 do
    
    monthly_payment = calculate_monthly_payment(principal, annual_rate, months)
    monthly_rate = calculate_monthly_rate(annual_rate)
    
    schedule = generate_schedule(
      principal,
      monthly_payment,
      monthly_rate,
      months,
      start_date
    )
    
    {:ok, schedule}
  rescue
    e -> {:error, e}
  end
  def calculate(_, _, _, _), do: {:error, :invalid_parameters}

  @doc """
  月次返済額を計算する（元利均等返済）。

  ## Examples

      iex> calculate_monthly_payment(Decimal.new("1000000"), Decimal.new("3.5"), 12)
      #Decimal<85151.66>

  """
  @spec calculate_monthly_payment(Decimal.t(), Decimal.t(), integer()) :: Decimal.t()
  def calculate_monthly_payment(principal, annual_rate, months) do
    monthly_rate = calculate_monthly_rate(annual_rate)
    
    if Decimal.compare(monthly_rate, Decimal.new(0)) == :eq do
      # 利率0%の場合は単純に均等割り
      principal
      |> Decimal.div(Decimal.new(months))
      |> Decimal.round(2)
    else
      # 元利均等返済の公式: P * r * (1+r)^n / ((1+r)^n - 1)
      one = Decimal.new(1)
      rate_plus_one = Decimal.add(one, monthly_rate)
      
      # (1+r)^n を計算
      power = power_decimal(rate_plus_one, months)
      
      # P * r * (1+r)^n
      numerator = 
        principal
        |> Decimal.mult(monthly_rate)
        |> Decimal.mult(power)
      
      # (1+r)^n - 1
      denominator = Decimal.sub(power, one)
      
      # 最終的な月次返済額
      numerator
      |> Decimal.div(denominator)
      |> Decimal.round(2)
    end
  end

  @doc """
  返済総額を計算する。

  ## Examples

      iex> calculate_total_payment(Decimal.new("1000000"), Decimal.new("3.5"), 12)
      {:ok, %{
        total_payment: #Decimal<1021819.92>,
        total_interest: #Decimal<21819.92>,
        monthly_payment: #Decimal<85151.66>
      }}

  """
  @spec calculate_total_payment(Decimal.t(), Decimal.t(), integer()) ::
    {:ok, %{
      total_payment: Decimal.t(),
      total_interest: Decimal.t(),
      monthly_payment: Decimal.t()
    }}
  def calculate_total_payment(principal, annual_rate, months) do
    monthly_payment = calculate_monthly_payment(principal, annual_rate, months)
    total_payment = Decimal.mult(monthly_payment, Decimal.new(months))
    total_interest = Decimal.sub(total_payment, principal)
    
    {:ok, %{
      total_payment: total_payment,
      total_interest: total_interest,
      monthly_payment: monthly_payment
    }}
  end

  # Private functions

  defp calculate_monthly_rate(annual_rate) do
    annual_rate
    |> Decimal.div(Decimal.new(100))  # パーセントを小数に
    |> Decimal.div(Decimal.new(12))   # 月利に変換
  end

  defp generate_schedule(principal, monthly_payment, monthly_rate, months, start_date) do
    initial_state = %{
      balance: principal,
      schedule: []
    }
    
    result = 
      Enum.reduce(1..months, initial_state, fn period, acc ->
        # 利息計算
        interest = 
          acc.balance
          |> Decimal.mult(monthly_rate)
          |> Decimal.round(2)
        
        # 元金返済額
        principal_payment = 
          monthly_payment
          |> Decimal.sub(interest)
          |> Decimal.round(2)
        
        # 最終回の調整
        {final_principal, final_payment} = 
          if period == months do
            # 最終回は残高を全額返済
            final_principal = acc.balance
            final_payment = Decimal.add(final_principal, interest)
            {final_principal, final_payment}
          else
            {principal_payment, monthly_payment}
          end
        
        # 新しい残高
        new_balance = 
          acc.balance
          |> Decimal.sub(final_principal)
          |> Decimal.max(Decimal.new(0))
          |> Decimal.round(2)
        
        # 返済日（月初を想定）
        payment_date = Date.add(start_date, (period - 1) * 30)
        
        schedule_item = %{
          period: period,
          date: payment_date,
          payment: final_payment,
          principal: final_principal,
          interest: interest,
          balance: new_balance
        }
        
        %{
          balance: new_balance,
          schedule: acc.schedule ++ [schedule_item]
        }
      end)
    
    result.schedule
  end

  # Decimal のべき乗計算
  defp power_decimal(base, exponent) when exponent >= 0 do
    Enum.reduce(1..exponent, Decimal.new(1), fn _, acc ->
      Decimal.mult(acc, base)
    end)
  end

  @doc """
  早期返済シミュレーション。
  
  指定した期間で全額返済する場合の返済額を計算。
  """
  @spec simulate_early_repayment(Decimal.t(), Decimal.t(), integer(), integer()) ::
    {:ok, %{
      original_total: Decimal.t(),
      early_repayment_total: Decimal.t(),
      savings: Decimal.t()
    }}
  def simulate_early_repayment(principal, annual_rate, original_months, early_months)
      when early_months > 0 and early_months < original_months do
    
    # 元の返済総額
    {:ok, original} = calculate_total_payment(principal, annual_rate, original_months)
    
    # 早期返済の場合の総額
    {:ok, early} = calculate_total_payment(principal, annual_rate, early_months)
    
    # 節約額
    savings = Decimal.sub(original.total_payment, early.total_payment)
    
    {:ok, %{
      original_total: original.total_payment,
      early_repayment_total: early.total_payment,
      savings: savings
    }}
  end
end
