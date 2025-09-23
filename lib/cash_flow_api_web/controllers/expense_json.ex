defmodule CashFlowApiWeb.ExpenseJSON do
  @moduledoc """
  経費データのJSON表現を担当するモジュール。
  """

  alias CashFlowApi.Expenses.{Expense, ExpenseAllocation}

  @doc """
  複数の経費をレンダリング
  """
  def index(%{expenses: expenses, meta: meta}) do
    %{
      data: for(expense <- expenses, do: data(expense)),
      meta: meta
    }
  end

  @doc """
  単一の経費をレンダリング
  """
  def show(%{expense: expense}) do
    %{data: data(expense)}
  end

  @doc """
  配賦をレンダリング
  """
  def allocations(%{allocations: allocations}) do
    %{
      data: for(allocation <- allocations, do: allocation_data(allocation))
    }
  end

  @doc """
  月次サマリーをレンダリング
  """
  def summary(%{summary: summary}) do
    %{
      data: %{
        monthly_total: decimal_to_string(summary.monthly_total),
        yearly_total: decimal_to_string(summary.yearly_total),
        reduction_potential: %{
          monthly: decimal_to_string(summary.reduction_potential.monthly),
          yearly: decimal_to_string(summary.reduction_potential.yearly)
        }
      }
    }
  end

  @doc """
  最適化提案をレンダリング
  """
  def optimization(%{suggestions: suggestions}) do
    %{
      data: %{
        reducible_expenses: for(expense <- suggestions.reducible, do: data(expense)),
        expiring_contracts: for(expense <- suggestions.expiring, do: data(expense)),
        unallocated_expenses: for(expense <- suggestions.unallocated, do: data(expense)),
        suggestions: for(suggestion <- suggestions.suggestions, do: suggestion_data(suggestion)),
        potential_savings: %{
          monthly: decimal_to_string(suggestions.potential_savings.monthly),
          yearly: decimal_to_string(suggestions.potential_savings.yearly)
        }
      }
    }
  end

  defp data(%Expense{} = expense) do
    %{
      id: expense.id,
      type: "expenses",
      attributes: %{
        name: expense.name,
        category: expense.category,
        amount: decimal_to_string(expense.amount),
        description: expense.description,
        is_reducible: expense.is_reducible,
        reduction_potential: expense.reduction_potential,
        priority: expense.priority,
        frequency: expense.frequency,
        vendor: expense.vendor,
        contract_end_date: date_to_string(expense.contract_end_date),
        notes: expense.notes,
        is_essential: expense.is_essential,
        start_date: date_to_string(expense.start_date),
        end_date: date_to_string(expense.end_date),
        monthly_amount: decimal_to_string(Expense.calculate_monthly_amount(expense)),
        yearly_amount: decimal_to_string(Expense.calculate_yearly_amount(expense)),
        inserted_at: datetime_to_string(expense.inserted_at),
        updated_at: datetime_to_string(expense.updated_at)
      },
      relationships: relationships(expense)
    }
  end

  defp relationships(%Expense{} = expense) do
    result = %{}
    
    result = 
      if Ecto.assoc_loaded?(expense.allocations) && expense.allocations != [] do
        Map.put(result, :allocations, %{
          data: for(allocation <- expense.allocations, do: %{
            id: allocation.id,
            type: "expense_allocations"
          })
        })
      else
        result
      end
    
    result
  end

  defp allocation_data(%ExpenseAllocation{} = allocation) do
    %{
      id: allocation.id,
      type: "expense_allocations",
      attributes: %{
        expense_id: allocation.expense_id,
        project_id: allocation.project_id,
        ratio: decimal_to_string(allocation.ratio),
        notes: allocation.notes
      },
      relationships: allocation_relationships(allocation)
    }
  end

  defp allocation_relationships(%ExpenseAllocation{} = allocation) do
    result = %{}
    
    result = 
      if Ecto.assoc_loaded?(allocation.project) && allocation.project do
        Map.put(result, :project, %{
          data: %{
            id: allocation.project.id,
            type: "projects",
            name: allocation.project.name
          }
        })
      else
        result
      end
    
    result
  end

  defp suggestion_data(suggestion) do
    %{
      type: suggestion.type,
      expense_id: suggestion.expense_id,
      expense_name: suggestion.expense_name,
      message: suggestion.message,
      priority: suggestion.priority
    }
  end

  # Helper functions

  defp decimal_to_string(nil), do: nil
  defp decimal_to_string(%Decimal{} = decimal) do
    Decimal.to_string(decimal)
  end
  defp decimal_to_string(value) when is_float(value) do
    Float.to_string(value)
  end
  defp decimal_to_string(value) when is_integer(value) do
    Integer.to_string(value)
  end
  defp decimal_to_string(value), do: value

  defp date_to_string(nil), do: nil
  defp date_to_string(%Date{} = date) do
    Date.to_iso8601(date)
  end
  defp date_to_string(date), do: date

  defp datetime_to_string(nil), do: nil
  defp datetime_to_string(%DateTime{} = datetime) do
    DateTime.to_iso8601(datetime)
  end
  defp datetime_to_string(%NaiveDateTime{} = datetime) do
    NaiveDateTime.to_iso8601(datetime)
  end
  defp datetime_to_string(datetime), do: datetime
end
