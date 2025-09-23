defmodule CashFlow.Tools.ROICalculation do
  @moduledoc """
  ツールROI計算ロジック
  """

  alias CashFlow.Tools.Tool

  @default_hourly_rate Decimal.new(5000)  # 時間あたり価値（円）

  @doc """
  ツールのROIを計算
  
  計算式:
  効果 = (time_saved × 時間価値) + revenue_contribution
  ROI = ((効果 - monthly_cost) / monthly_cost) × 100
  """
  @spec calculate(Tool.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def calculate(%Tool{} = tool, opts \\ []) do
    hourly_rate = Keyword.get(opts, :hourly_rate, @default_hourly_rate)
    window_months = Keyword.get(opts, :window_months, 12)

    # 時間節約の価値計算
    time_value = tool.time_saved
                |> Decimal.new()
                |> Decimal.mult(hourly_rate)

    # 月次の総効果
    monthly_benefit = Decimal.add(time_value, tool.revenue_contribution || Decimal.new(0))

    # ROI計算
    roi_percentage = calculate_roi_percentage(monthly_benefit, tool.monthly_cost)

    # 回収期間（月数）
    payback_period = calculate_payback_period(monthly_benefit, tool.monthly_cost)

    # 期間内の累積効果
    total_benefit = Decimal.mult(monthly_benefit, Decimal.new(window_months))
    total_cost = Decimal.mult(tool.monthly_cost, Decimal.new(window_months))
    net_benefit = Decimal.sub(total_benefit, total_cost)

    result = %{
      tool_id: tool.id,
      tool_name: tool.name,
      monthly_cost: Decimal.to_string(tool.monthly_cost),
      monthly_benefit: Decimal.to_string(monthly_benefit),
      time_saved_hours: tool.time_saved,
      time_saved_value: Decimal.to_string(time_value),
      revenue_contribution: Decimal.to_string(tool.revenue_contribution || Decimal.new(0)),
      roi_percentage: roi_percentage,
      payback_period_months: payback_period,
      window_months: window_months,
      total_benefit: Decimal.to_string(total_benefit),
      total_cost: Decimal.to_string(total_cost),
      net_benefit: Decimal.to_string(net_benefit),
      calculation_params: %{
        hourly_rate: Decimal.to_string(hourly_rate),
        window_months: window_months
      }
    }

    {:ok, result}
  rescue
    error -> {:error, error}
  end

  # ROI率の計算
  defp calculate_roi_percentage(benefit, cost) do
    if Decimal.gt?(cost, 0) do
      benefit
      |> Decimal.sub(cost)
      |> Decimal.div(cost)
      |> Decimal.mult(100)
      |> Decimal.round(2)
      |> Decimal.to_string()
    else
      "N/A"
    end
  end

  # 回収期間の計算（月数）
  defp calculate_payback_period(monthly_benefit, monthly_cost) do
    net_monthly = Decimal.sub(monthly_benefit, monthly_cost)
    
    cond do
      Decimal.lte?(net_monthly, 0) -> nil  # 回収不可
      Decimal.eq?(monthly_cost, 0) -> 0    # コストなし
      true ->
        monthly_cost
        |> Decimal.div(net_monthly)
        |> Decimal.round(1)
        |> Decimal.to_float()
    end
  end

  @doc """
  複数ツールの総合ROI計算
  """
  @spec calculate_portfolio_roi([Tool.t()], keyword()) :: {:ok, map()} | {:error, term()}
  def calculate_portfolio_roi(tools, opts \\ []) when is_list(tools) do
    hourly_rate = Keyword.get(opts, :hourly_rate, @default_hourly_rate)
    window_months = Keyword.get(opts, :window_months, 12)

    # 各ツールのROI計算
    tool_results = Enum.map(tools, fn tool ->
      case calculate(tool, opts) do
        {:ok, result} -> result
        _ -> nil
      end
    end)
    |> Enum.filter(&(&1 != nil))

    # 合計値の計算
    total_monthly_cost = tools
                         |> Enum.map(& &1.monthly_cost)
                         |> Enum.reduce(Decimal.new(0), &Decimal.add/2)

    total_time_saved = Enum.sum(Enum.map(tools, & &1.time_saved))

    total_revenue_contribution = tools
                                |> Enum.map(&(&1.revenue_contribution || Decimal.new(0)))
                                |> Enum.reduce(Decimal.new(0), &Decimal.add/2)

    total_time_value = total_time_saved
                      |> Decimal.new()
                      |> Decimal.mult(hourly_rate)

    total_monthly_benefit = Decimal.add(total_time_value, total_revenue_contribution)

    # ポートフォリオROI
    portfolio_roi = calculate_roi_percentage(total_monthly_benefit, total_monthly_cost)

    result = %{
      tools_count: length(tools),
      total_monthly_cost: Decimal.to_string(total_monthly_cost),
      total_monthly_benefit: Decimal.to_string(total_monthly_benefit),
      total_time_saved_hours: total_time_saved,
      total_time_saved_value: Decimal.to_string(total_time_value),
      total_revenue_contribution: Decimal.to_string(total_revenue_contribution),
      portfolio_roi_percentage: portfolio_roi,
      individual_tools: tool_results,
      calculation_params: %{
        hourly_rate: Decimal.to_string(hourly_rate),
        window_months: window_months
      }
    }

    {:ok, result}
  rescue
    error -> {:error, error}
  end
end
