defmodule CashFlow.Tools.ToolTest do
  @moduledoc false
  use CashFlow.DataCase
  alias CashFlow.Tools.Tool

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        name: "GitHub Enterprise",
        monthly_cost: "5000"
      }
      
      changeset = Tool.changeset(%Tool{}, attrs)
      assert changeset.valid?
    end

    test "invalid changeset without name" do
      attrs = %{monthly_cost: "5000"}
      
      changeset = Tool.changeset(%Tool{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).name
    end

    test "invalid changeset with negative monthly_cost" do
      attrs = %{
        name: "Test Tool",
        monthly_cost: "-100"
      }
      
      changeset = Tool.changeset(%Tool{}, attrs)
      refute changeset.valid?
      assert "must be greater than or equal to 0" in errors_on(changeset).monthly_cost
    end

    test "invalid changeset with negative time_saved" do
      attrs = %{
        name: "Test Tool",
        monthly_cost: "5000",
        time_saved: -10
      }
      
      changeset = Tool.changeset(%Tool{}, attrs)
      refute changeset.valid?
      assert "must be greater than or equal to 0" in errors_on(changeset).time_saved
    end

    test "valid changeset with all optional fields" do
      attrs = %{
        name: "Comprehensive Tool",
        category: "Development",
        monthly_cost: "10000",
        time_saved: 20,
        revenue_contribution: "50000",
        description: "A comprehensive development tool",
        status: "active",
        vendor: "Tech Corp",
        contract_end_date: ~D[2025-12-31],
        notes: "Annual contract"
      }
      
      changeset = Tool.changeset(%Tool{}, attrs)
      assert changeset.valid?
    end
  end
end
