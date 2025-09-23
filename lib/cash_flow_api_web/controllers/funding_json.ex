defmodule CashFlowApiWeb.FundingJSON do
  @moduledoc """
  資金調達データのJSON表現を担当するモジュール。
  """

  alias CashFlowApi.Financing.Funding

  @doc """
  複数の資金調達をレンダリング
  """
  def index(%{fundings: fundings, meta: meta}) do
    %{
      data: for(funding <- fundings, do: data(funding)),
      meta: meta
    }
  end

  @doc """
  単一の資金調達をレンダリング
  """
  def show(%{funding: funding}) do
    %{data: data(funding)}
  end

  @doc """
  返済スケジュールをレンダリング
  """
  def repayment_schedule(%{schedule: schedule, funding: funding}) do
    %{
      data: %{
        funding_id: funding.id,
        type: funding.type,
        principal: decimal_to_string(funding.amount),
        interest_rate: decimal_to_string(funding.interest_rate),
        repayment_period: funding.repayment_period,
        schedule: for(item <- schedule, do: schedule_item(item))
      }
    }
  end

  @doc """
  統計情報をレンダリング
  """
  def stats(%{stats: stats}) do
    %{
      data: %{
        total_funding: decimal_to_string(stats.total_funding),
        monthly_repayments: decimal_to_string(stats.monthly_repayments)
      }
    }
  end

  defp data(%Funding{} = funding) do
    %{
      id: funding.id,
      type: funding.type,
      attributes: %{
        source: funding.source,
        amount: decimal_to_string(funding.amount),
        date: date_to_string(funding.date),
        status: funding.status,
        interest_rate: decimal_to_string(funding.interest_rate),
        repayment_period: funding.repayment_period,
        monthly_payment: decimal_to_string(funding.monthly_payment),
        due_date: date_to_string(funding.due_date),
        conditions: funding.conditions,
        notes: funding.notes,
        project_id: funding.project_id,
        inserted_at: datetime_to_string(funding.inserted_at),
        updated_at: datetime_to_string(funding.updated_at)
      },
      relationships: relationships(funding)
    }
  end

  defp relationships(%Funding{} = funding) do
    result = %{}
    
    result = 
      if Ecto.assoc_loaded?(funding.project) && funding.project do
        Map.put(result, :project, %{
          data: %{
            id: funding.project.id,
            type: "projects"
          }
        })
      else
        result
      end
    
    result
  end

  defp schedule_item(item) do
    %{
      period: item.period,
      date: date_to_string(item.date),
      payment: decimal_to_string(item.payment),
      principal: decimal_to_string(item.principal),
      interest: decimal_to_string(item.interest),
      balance: decimal_to_string(item.balance)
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
