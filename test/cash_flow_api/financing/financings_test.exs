defmodule CashFlowApi.Financing.FinancingsTest do
  use CashFlowApi.DataCase, async: true

  alias CashFlowApi.Financing.{Financings, Funding}
  alias Decimal

  describe "fundings" do
    @valid_attrs %{
      type: "loan",
      source: "A銀行",
      amount: "1000000",
      date: ~D[2025-10-01],
      status: "received",
      interest_rate: "3.5",
      repayment_period: 12,
      conditions: "特別条件",
      notes: "備考"
    }
    
    @update_attrs %{
      status: "pending",
      amount: "1500000",
      interest_rate: "4.0"
    }
    
    @invalid_attrs %{
      type: nil,
      source: nil,
      amount: nil,
      date: nil,
      status: nil
    }

    test "list_fundings/1 returns all fundings" do
      funding = funding_fixture()
      
      assert {:ok, result} = Financings.list_fundings()
      assert length(result.data) == 1
      assert List.first(result.data).id == funding.id
    end

    test "list_fundings/1 with filters" do
      _loan = funding_fixture(type: "loan", status: "received")
      grant = funding_fixture(type: "grant", status: "pending")
      
      assert {:ok, result} = Financings.list_fundings(
        filters: %{"type" => "grant", "status" => "pending"}
      )
      
      assert length(result.data) == 1
      assert List.first(result.data).id == grant.id
    end

    test "list_fundings/1 with sorting" do
      funding1 = funding_fixture(amount: "100000", date: ~D[2025-01-01])
      funding2 = funding_fixture(amount: "200000", date: ~D[2025-02-01])
      
      assert {:ok, result} = Financings.list_fundings(sort: "-date")
      
      assert [first, second] = result.data
      assert first.id == funding2.id
      assert second.id == funding1.id
    end

    test "get_funding/1 returns the funding with given id" do
      funding = funding_fixture()
      
      assert {:ok, fetched} = Financings.get_funding(funding.id)
      assert fetched.id == funding.id
    end

    test "get_funding/1 returns error for non-existent funding" do
      assert {:error, :not_found} = Financings.get_funding(Ecto.UUID.generate())
    end

    test "create_funding/1 with valid data creates a funding" do
      assert {:ok, %Funding{} = funding} = Financings.create_funding(@valid_attrs)
      
      assert funding.type == :loan
      assert funding.source == "A銀行"
      assert Decimal.equal?(funding.amount, Decimal.new("1000000"))
      assert funding.date == ~D[2025-10-01]
      assert funding.status == :received
      assert Decimal.equal?(funding.interest_rate, Decimal.new("3.5"))
      assert funding.repayment_period == 12
      
      # 月次返済額が自動計算されているか確認
      assert funding.monthly_payment
      assert Decimal.compare(funding.monthly_payment, Decimal.new(0)) == :gt
    end

    test "create_funding/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Financings.create_funding(@invalid_attrs)
    end

    test "create_funding/1 loan requires interest_rate and repayment_period" do
      attrs = %{
        type: "loan",
        source: "B銀行",
        amount: "500000",
        date: ~D[2025-10-01],
        status: "planned"
        # interest_rate と repayment_period を意図的に省略
      }
      
      assert {:error, %Ecto.Changeset{} = changeset} = Financings.create_funding(attrs)
      assert "can't be blank" in errors_on(changeset).interest_rate
      assert "can't be blank" in errors_on(changeset).repayment_period
    end

    test "create_funding/1 investment does not require interest_rate" do
      attrs = %{
        type: "investment",
        source: "VC Fund",
        amount: "5000000",
        date: ~D[2025-10-01],
        status: "received"
      }
      
      assert {:ok, %Funding{} = funding} = Financings.create_funding(attrs)
      assert funding.type == :investment
      assert is_nil(funding.interest_rate)
      assert is_nil(funding.repayment_period)
      assert is_nil(funding.monthly_payment)
    end

    test "update_funding/2 with valid data updates the funding" do
      funding = funding_fixture()
      
      assert {:ok, %Funding{} = updated} = Financings.update_funding(funding, @update_attrs)
      
      assert updated.status == :pending
      assert Decimal.equal?(updated.amount, Decimal.new("1500000"))
      assert Decimal.equal?(updated.interest_rate, Decimal.new("4.0"))
      
      # 月次返済額が再計算されているか確認
      assert updated.monthly_payment
      refute Decimal.equal?(updated.monthly_payment, funding.monthly_payment)
    end

    test "delete_funding/1 deletes the funding" do
      funding = funding_fixture()
      
      assert {:ok, %Funding{}} = Financings.delete_funding(funding)
      assert {:error, :not_found} = Financings.get_funding(funding.id)
    end

    test "update_funding_status/2 updates only the status" do
      funding = funding_fixture(status: "planned")
      
      assert {:ok, updated} = Financings.update_funding_status(funding, "received")
      assert updated.status == :received
      
      # 他のフィールドは変更されていないことを確認
      assert Decimal.equal?(updated.amount, funding.amount)
    end

    test "calculate_total_funding/1 calculates sum of fundings" do
      funding_fixture(amount: "1000000", status: "received", date: ~D[2025-01-15])
      funding_fixture(amount: "2000000", status: "received", date: ~D[2025-02-15])
      funding_fixture(amount: "500000", status: "pending", date: ~D[2025-03-15])
      
      # 全てのreceived状態の資金調達の合計
      assert {:ok, total} = Financings.calculate_total_funding(status: "received")
      assert Decimal.equal?(total, Decimal.new("3000000"))
      
      # 期間を指定
      assert {:ok, total} = Financings.calculate_total_funding(
        from: ~D[2025-01-01],
        to: ~D[2025-01-31],
        status: "received"
      )
      assert Decimal.equal?(total, Decimal.new("1000000"))
    end

    test "calculate_monthly_repayments/1 calculates monthly loan payments" do
      # ローンタイプの資金調達を作成（月次返済額が自動計算される）
      funding_fixture(
        type: "loan",
        status: "received",
        amount: "1000000",
        interest_rate: "3.5",
        repayment_period: 12
      )
      
      funding_fixture(
        type: "loan",
        status: "received", 
        amount: "2000000",
        interest_rate: "4.0",
        repayment_period: 24
      )
      
      # 投資タイプ（返済なし）
      funding_fixture(type: "investment", status: "received", amount: "5000000")
      
      assert {:ok, total} = Financings.calculate_monthly_repayments()
      
      # 合計が0より大きいことを確認（正確な値は返済計算ロジックに依存）
      assert Decimal.compare(total, Decimal.new(0)) == :gt
    end

    test "change_funding/1 returns a funding changeset" do
      funding = funding_fixture()
      
      changeset = Financings.change_funding(funding)
      assert %Ecto.Changeset{} = changeset
    end
  end

  # Helper functions

  defp funding_fixture(attrs \\ %{}) do
    merged_attrs = 
      @valid_attrs
      |> Map.merge(attrs)
      |> Map.new(fn {k, v} -> {to_string(k), v} end)
    
    {:ok, funding} = Financings.create_funding(merged_attrs)
    funding
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
