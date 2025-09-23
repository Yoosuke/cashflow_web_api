defmodule CashFlowApi.Expenses.ExpensesTest do
  use CashFlowApi.DataCase, async: true

  alias CashFlowApi.Expenses.{Expenses, Expense, ExpenseAllocation}
  alias CashFlowApi.Projects.Projects
  alias Decimal

  describe "expenses" do
    @valid_attrs %{
      name: "AWS利用料",
      category: "variable",
      amount: "50000",
      frequency: "monthly",
      vendor: "Amazon Web Services",
      is_reducible: true,
      reduction_potential: 20,
      priority: "medium",
      is_essential: false,
      description: "クラウドインフラ費用",
      notes: "使用量に応じて変動"
    }
    
    @update_attrs %{
      amount: "60000",
      reduction_potential: 30,
      priority: "high"
    }
    
    @invalid_attrs %{
      name: nil,
      category: nil,
      amount: nil,
      frequency: nil
    }

    test "list_expenses/1 returns all expenses" do
      expense = expense_fixture()
      
      assert {:ok, result} = Expenses.list_expenses()
      assert length(result.data) == 1
      assert List.first(result.data).id == expense.id
    end

    test "list_expenses/1 with filters" do
      _fixed = expense_fixture(category: "fixed", vendor: "Office Corp")
      variable = expense_fixture(category: "variable", vendor: "AWS")
      
      assert {:ok, result} = Expenses.list_expenses(
        filters: %{"category" => "variable", "vendor" => "AWS"}
      )
      
      assert length(result.data) == 1
      assert List.first(result.data).id == variable.id
    end

    test "list_expenses/1 with sorting" do
      expense1 = expense_fixture(amount: "30000", name: "B Expense")
      expense2 = expense_fixture(amount: "60000", name: "A Expense")
      
      assert {:ok, result} = Expenses.list_expenses(sort: "-amount")
      
      assert [first, second] = result.data
      assert first.id == expense2.id
      assert second.id == expense1.id
    end

    test "get_expense/1 returns the expense with given id" do
      expense = expense_fixture()
      
      assert {:ok, fetched} = Expenses.get_expense(expense.id)
      assert fetched.id == expense.id
    end

    test "get_expense/1 returns error for non-existent expense" do
      assert {:error, :not_found} = Expenses.get_expense(Ecto.UUID.generate())
    end

    test "create_expense/1 with valid data creates an expense" do
      assert {:ok, %Expense{} = expense} = Expenses.create_expense(@valid_attrs)
      
      assert expense.name == "AWS利用料"
      assert expense.category == :variable
      assert Decimal.equal?(expense.amount, Decimal.new("50000"))
      assert expense.frequency == :monthly
      assert expense.vendor == "Amazon Web Services"
      assert expense.is_reducible == true
      assert expense.reduction_potential == 20
      assert expense.priority == :medium
      assert expense.is_essential == false
    end

    test "create_expense/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Expenses.create_expense(@invalid_attrs)
    end

    test "create_expense/1 validates reduction potential when reducible" do
      attrs = Map.merge(@valid_attrs, %{is_reducible: true, reduction_potential: 0})
      
      assert {:error, %Ecto.Changeset{} = changeset} = Expenses.create_expense(attrs)
      assert "must be greater than 0 when expense is reducible" in errors_on(changeset).reduction_potential
    end

    test "create_expense/1 sets reduction_potential to 0 when not reducible" do
      attrs = Map.merge(@valid_attrs, %{is_reducible: false, reduction_potential: 50})
      
      assert {:ok, expense} = Expenses.create_expense(attrs)
      assert expense.reduction_potential == 0
    end

    test "update_expense/2 with valid data updates the expense" do
      expense = expense_fixture()
      
      assert {:ok, %Expense{} = updated} = Expenses.update_expense(expense, @update_attrs)
      
      assert Decimal.equal?(updated.amount, Decimal.new("60000"))
      assert updated.reduction_potential == 30
      assert updated.priority == :high
    end

    test "delete_expense/1 deletes the expense" do
      expense = expense_fixture()
      
      assert {:ok, %Expense{}} = Expenses.delete_expense(expense)
      assert {:error, :not_found} = Expenses.get_expense(expense.id)
    end

    test "calculate_monthly_total/1 calculates monthly expenses" do
      expense_fixture(amount: "10000", frequency: "monthly", category: "fixed")
      expense_fixture(amount: "30000", frequency: "quarterly", category: "fixed") # 10000/month
      expense_fixture(amount: "120000", frequency: "yearly", category: "variable") # 10000/month
      
      # 全ての月額合計
      assert {:ok, total} = Expenses.calculate_monthly_total()
      assert Decimal.equal?(total, Decimal.new("30000"))
      
      # カテゴリ別
      assert {:ok, total} = Expenses.calculate_monthly_total(category: :fixed)
      assert Decimal.equal?(total, Decimal.new("20000"))
    end

    test "calculate_yearly_total/1 calculates yearly expenses" do
      expense_fixture(amount: "10000", frequency: "monthly") # 120000/year
      expense_fixture(amount: "30000", frequency: "quarterly") # 120000/year
      expense_fixture(amount: "60000", frequency: "yearly") # 60000/year
      
      assert {:ok, total} = Expenses.calculate_yearly_total()
      assert Decimal.equal?(total, Decimal.new("300000"))
    end

    test "calculate_reduction_potential/0 calculates reducible amounts" do
      expense_fixture(
        amount: "100000",
        frequency: "monthly",
        is_reducible: true,
        reduction_potential: 20
      )
      expense_fixture(
        amount: "50000",
        frequency: "monthly",
        is_reducible: true,
        reduction_potential: 40
      )
      expense_fixture(
        amount: "200000",
        frequency: "monthly",
        is_reducible: false
      )
      
      assert {:ok, result} = Expenses.calculate_reduction_potential()
      
      # 月次削減可能額: 100000*0.2 + 50000*0.4 = 40000
      assert Decimal.equal?(result.monthly, Decimal.new("40000"))
      assert Decimal.equal?(result.yearly, Decimal.new("480000"))
      assert length(result.expenses) == 2
    end

    test "get_expiring_contracts/1 returns contracts ending soon" do
      expense_fixture(
        vendor: "Vendor A",
        contract_end_date: Date.add(Date.utc_today(), 15)
      )
      expense_fixture(
        vendor: "Vendor B",
        contract_end_date: Date.add(Date.utc_today(), 45)
      )
      expense_fixture(
        vendor: "Vendor C",
        contract_end_date: Date.add(Date.utc_today(), 90)
      )
      expense_fixture(vendor: "Vendor D") # No end date
      
      # 30日以内
      assert {:ok, expenses} = Expenses.get_expiring_contracts(days: 30)
      assert length(expenses) == 1
      
      # 60日以内
      assert {:ok, expenses} = Expenses.get_expiring_contracts(days: 60)
      assert length(expenses) == 2
    end

    test "generate_optimization_suggestions/0 generates suggestions" do
      # 削減可能な経費
      expense_fixture(
        name: "高削減可能経費",
        is_reducible: true,
        reduction_potential: 50,
        amount: "100000"
      )
      
      # 契約終了予定
      expense_fixture(
        name: "もうすぐ終了",
        contract_end_date: Date.add(Date.utc_today(), 10)
      )
      
      # 配賦なしのプロジェクト固有経費
      expense_fixture(
        name: "配賦なし経費",
        category: "project_specific"
      )
      
      assert {:ok, suggestions} = Expenses.generate_optimization_suggestions()
      
      assert length(suggestions.reducible) > 0
      assert length(suggestions.expiring) > 0
      assert length(suggestions.unallocated) > 0
      assert length(suggestions.suggestions) > 0
      assert suggestions.potential_savings.monthly
      assert suggestions.potential_savings.yearly
    end
  end

  describe "expense allocations" do
    test "create_allocations/2 creates allocations for expense" do
      expense = expense_fixture()
      project1 = project_fixture(name: "Project 1")
      project2 = project_fixture(name: "Project 2")
      
      allocations_attrs = [
        %{project_id: project1.id, ratio: "60", notes: "Main project"},
        %{project_id: project2.id, ratio: "40", notes: "Sub project"}
      ]
      
      assert {:ok, allocations} = Expenses.create_allocations(expense, allocations_attrs)
      assert length(allocations) == 2
      
      [alloc1, alloc2] = allocations
      assert alloc1.expense_id == expense.id
      assert alloc1.project_id == project1.id
      assert Decimal.equal?(alloc1.ratio, Decimal.new("60"))
      
      assert alloc2.expense_id == expense.id
      assert alloc2.project_id == project2.id
      assert Decimal.equal?(alloc2.ratio, Decimal.new("40"))
    end

    test "create_allocations/2 validates total ratio does not exceed 100" do
      expense = expense_fixture()
      project1 = project_fixture(name: "Project 1")
      project2 = project_fixture(name: "Project 2")
      
      allocations_attrs = [
        %{project_id: project1.id, ratio: "60"},
        %{project_id: project2.id, ratio: "50"} # Total: 110%
      ]
      
      assert {:error, :ratio_exceeds_100} = Expenses.create_allocations(expense, allocations_attrs)
    end

    test "create_allocations/2 replaces existing allocations" do
      expense = expense_fixture()
      project1 = project_fixture(name: "Project 1")
      project2 = project_fixture(name: "Project 2")
      project3 = project_fixture(name: "Project 3")
      
      # 最初の配賦
      allocations1 = [
        %{project_id: project1.id, ratio: "100"}
      ]
      assert {:ok, _} = Expenses.create_allocations(expense, allocations1)
      
      # 配賦を更新
      allocations2 = [
        %{project_id: project2.id, ratio: "60"},
        %{project_id: project3.id, ratio: "40"}
      ]
      assert {:ok, new_allocations} = Expenses.create_allocations(expense, allocations2)
      
      # 新しい配賦が作成されたことを確認
      assert length(new_allocations) == 2
      
      # 古い配賦が削除されたことを確認
      {:ok, current_allocations} = Expenses.get_allocations(expense)
      assert length(current_allocations) == 2
      assert Enum.all?(current_allocations, fn a -> 
        a.project_id in [project2.id, project3.id]
      end)
    end

    test "get_allocations/1 returns allocations for expense" do
      expense = expense_fixture()
      project = project_fixture()
      
      Expenses.create_allocations(expense, [
        %{project_id: project.id, ratio: "100"}
      ])
      
      assert {:ok, allocations} = Expenses.get_allocations(expense)
      assert length(allocations) == 1
      assert List.first(allocations).project_id == project.id
    end
  end

  describe "expense calculations" do
    test "calculate_monthly_amount/1 converts different frequencies" do
      monthly = %Expense{amount: Decimal.new("12000"), frequency: :monthly}
      quarterly = %Expense{amount: Decimal.new("36000"), frequency: :quarterly}
      yearly = %Expense{amount: Decimal.new("120000"), frequency: :yearly}
      one_time = %Expense{amount: Decimal.new("50000"), frequency: :one_time}
      
      assert Decimal.equal?(Expense.calculate_monthly_amount(monthly), Decimal.new("12000"))
      assert Decimal.equal?(Expense.calculate_monthly_amount(quarterly), Decimal.new("12000"))
      assert Decimal.equal?(Expense.calculate_monthly_amount(yearly), Decimal.new("10000"))
      assert Decimal.equal?(Expense.calculate_monthly_amount(one_time), Decimal.new("0"))
    end

    test "calculate_yearly_amount/1 converts different frequencies" do
      monthly = %Expense{amount: Decimal.new("10000"), frequency: :monthly}
      quarterly = %Expense{amount: Decimal.new("30000"), frequency: :quarterly}
      yearly = %Expense{amount: Decimal.new("100000"), frequency: :yearly}
      one_time = %Expense{amount: Decimal.new("50000"), frequency: :one_time}
      
      assert Decimal.equal?(Expense.calculate_yearly_amount(monthly), Decimal.new("120000"))
      assert Decimal.equal?(Expense.calculate_yearly_amount(quarterly), Decimal.new("120000"))
      assert Decimal.equal?(Expense.calculate_yearly_amount(yearly), Decimal.new("100000"))
      assert Decimal.equal?(Expense.calculate_yearly_amount(one_time), Decimal.new("50000"))
    end
  end

  # Helper functions

  defp expense_fixture(attrs \\ %{}) do
    merged_attrs = 
      @valid_attrs
      |> Map.merge(attrs)
      |> Map.new(fn {k, v} -> {to_string(k), v} end)
    
    {:ok, expense} = Expenses.create_expense(merged_attrs)
    expense
  end

  defp project_fixture(attrs \\ %{}) do
    default_attrs = %{
      name: "Test Project",
      status: "active",
      contract_type: "fixed",
      monthly_revenue: "100000",
      start_date: Date.utc_today()
    }
    
    merged_attrs = 
      default_attrs
      |> Map.merge(attrs)
      |> Map.new(fn {k, v} -> {to_string(k), v} end)
    
    {:ok, project} = Projects.create_project(merged_attrs)
    project
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
