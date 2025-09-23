defmodule CashFlowApiWeb.ToolJSON do
  @moduledoc """
  Tool JSON ビュー
  """

  alias CashFlow.Tools.Tool

  @doc """
  一覧表示用
  """
  def index(%{entries: tools, meta: meta}) do
    %{
      data: Enum.map(tools, &tool_json/1),
      meta: meta
    }
  end

  @doc """
  詳細表示用
  """
  def show(%{tool: tool}) do
    %{
      data: tool_json(tool)
    }
  end

  # Tool情報のJSON化
  defp tool_json(%Tool{} = tool) do
    %{
      id: tool.id,
      attributes: %{
        name: tool.name,
        category: tool.category,
        monthly_cost: Decimal.to_string(tool.monthly_cost || 0),
        time_saved: tool.time_saved || 0,
        revenue_contribution: Decimal.to_string(tool.revenue_contribution || 0),
        description: tool.description,
        status: to_string(tool.status),
        vendor: tool.vendor,
        contract_end_date: format_date(tool.contract_end_date),
        notes: tool.notes,
        inserted_at: tool.inserted_at,
        updated_at: tool.updated_at
      }
    }
  end

  defp format_date(nil), do: nil
  defp format_date(date), do: Date.to_iso8601(date)
end
