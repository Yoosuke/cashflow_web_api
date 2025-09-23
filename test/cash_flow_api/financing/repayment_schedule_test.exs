defmodule CashFlowApi.Financing.RepaymentScheduleTest do
  use ExUnit.Case, async: true
  
  alias CashFlowApi.Financing.RepaymentSchedule
  alias Decimal

  describe "calculate/4" do
    test "calculates correct schedule for a simple loan" do
      principal = Decimal.new("1000000")
      annual_rate = Decimal.new("3.5")
      months = 12
      start_date = ~D[2025-10-01]
      
      assert {:ok, schedule} = RepaymentSchedule.calculate(
        principal,
        annual_rate,
        months,
        start_date
      )
      
      # スケジュールが12回分あることを確認
      assert length(schedule) == 12
      
      # 最初の返済を確認
      first = List.first(schedule)
      assert first.period == 1
      assert first.date == ~D[2025-10-01]
      assert Decimal.compare(first.payment, Decimal.new(0)) == :gt
      assert Decimal.compare(first.principal, Decimal.new(0)) == :gt
      assert Decimal.compare(first.interest, Decimal.new(0)) == :gt
      
      # 最後の返済を確認
      last = List.last(schedule)
      assert last.period == 12
      assert Decimal.compare(last.balance, Decimal.new(0.01)) == :lt  # ほぼ0
      
      # 元金の合計が元の金額とほぼ等しいことを確認
      total_principal = 
        schedule
        |> Enum.map(& &1.principal)
        |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
      
      diff = Decimal.abs(Decimal.sub(total_principal, principal))
      assert Decimal.compare(diff, Decimal.new(1)) == :lt  # 誤差1円以内
    end

    test "calculates correct schedule for zero interest loan" do
      principal = Decimal.new("120000")
      annual_rate = Decimal.new("0")
      months = 12
      start_date = ~D[2025-10-01]
      
      assert {:ok, schedule} = RepaymentSchedule.calculate(
        principal,
        annual_rate,
        months,
        start_date
      )
      
      # 利息なしの場合、月次返済額は均等
      expected_payment = Decimal.div(principal, Decimal.new(months))
      
      Enum.each(schedule, fn item ->
        assert Decimal.equal?(item.interest, Decimal.new(0))
        # 最終回以外は均等払い
        if item.period < 12 do
          assert Decimal.compare(
            Decimal.abs(Decimal.sub(item.payment, expected_payment)),
            Decimal.new(1)
          ) == :lt
        end
      end)
    end

    test "returns error for invalid parameters" do
      assert {:error, :invalid_parameters} = RepaymentSchedule.calculate(
        Decimal.new("1000000"),
        Decimal.new("3.5"),
        0,  # 無効な期間
        ~D[2025-10-01]
      )
      
      assert {:error, :invalid_parameters} = RepaymentSchedule.calculate(
        Decimal.new("1000000"),
        Decimal.new("3.5"),
        -1,  # 負の期間
        ~D[2025-10-01]
      )
    end
  end

  describe "calculate_monthly_payment/3" do
    test "calculates correct monthly payment for standard loan" do
      principal = Decimal.new("1000000")
      annual_rate = Decimal.new("3.5")
      months = 12
      
      payment = RepaymentSchedule.calculate_monthly_payment(
        principal,
        annual_rate,
        months
      )
      
      # 月次返済額が妥当な範囲にあることを確認
      # 1,000,000円を12ヶ月で返済 ≈ 83,333円/月 + 利息
      assert Decimal.compare(payment, Decimal.new("83000")) == :gt
      assert Decimal.compare(payment, Decimal.new("90000")) == :lt
    end

    test "calculates correct payment for zero interest" do
      principal = Decimal.new("120000")
      annual_rate = Decimal.new("0")
      months = 12
      
      payment = RepaymentSchedule.calculate_monthly_payment(
        principal,
        annual_rate,
        months
      )
      
      # 利息なしの場合、単純に均等割り
      expected = Decimal.div(principal, Decimal.new(months))
      assert Decimal.equal?(payment, expected)
    end

    test "handles high interest rate" do
      principal = Decimal.new("100000")
      annual_rate = Decimal.new("18")  # 18% 年利
      months = 12
      
      payment = RepaymentSchedule.calculate_monthly_payment(
        principal,
        annual_rate,
        months
      )
      
      # 高金利の場合、返済額が大きくなる
      assert Decimal.compare(payment, Decimal.new("9000")) == :gt
    end
  end

  describe "calculate_total_payment/3" do
    test "calculates total payment and interest correctly" do
      principal = Decimal.new("1000000")
      annual_rate = Decimal.new("3.5")
      months = 12
      
      assert {:ok, result} = RepaymentSchedule.calculate_total_payment(
        principal,
        annual_rate,
        months
      )
      
      # 返済総額は元金より大きい
      assert Decimal.compare(result.total_payment, principal) == :gt
      
      # 利息は0より大きい
      assert Decimal.compare(result.total_interest, Decimal.new(0)) == :gt
      
      # 総額 = 元金 + 利息
      calculated_total = Decimal.add(principal, result.total_interest)
      assert Decimal.equal?(result.total_payment, calculated_total)
      
      # 月次返済額 × 回数 = 総額
      calculated_from_monthly = Decimal.mult(result.monthly_payment, Decimal.new(months))
      diff = Decimal.abs(Decimal.sub(calculated_from_monthly, result.total_payment))
      assert Decimal.compare(diff, Decimal.new(1)) == :lt  # 誤差1円以内
    end

    test "zero interest loan has no interest" do
      principal = Decimal.new("120000")
      annual_rate = Decimal.new("0")
      months = 12
      
      assert {:ok, result} = RepaymentSchedule.calculate_total_payment(
        principal,
        annual_rate,
        months
      )
      
      assert Decimal.equal?(result.total_interest, Decimal.new(0))
      assert Decimal.equal?(result.total_payment, principal)
    end
  end

  describe "simulate_early_repayment/4" do
    test "calculates savings from early repayment" do
      principal = Decimal.new("1000000")
      annual_rate = Decimal.new("5.0")
      original_months = 36
      early_months = 12
      
      assert {:ok, result} = RepaymentSchedule.simulate_early_repayment(
        principal,
        annual_rate,
        original_months,
        early_months
      )
      
      # 早期返済の方が総額が少ない
      assert Decimal.compare(result.early_repayment_total, result.original_total) == :lt
      
      # 節約額が正
      assert Decimal.compare(result.savings, Decimal.new(0)) == :gt
    end

    test "more early repayment means more savings" do
      principal = Decimal.new("1000000")
      annual_rate = Decimal.new("5.0")
      original_months = 60
      
      # 12ヶ月で返済
      assert {:ok, result_12} = RepaymentSchedule.simulate_early_repayment(
        principal,
        annual_rate,
        original_months,
        12
      )
      
      # 24ヶ月で返済
      assert {:ok, result_24} = RepaymentSchedule.simulate_early_repayment(
        principal,
        annual_rate,
        original_months,
        24
      )
      
      # 早く返すほど節約額が大きい
      assert Decimal.compare(result_12.savings, result_24.savings) == :gt
    end
  end
end
