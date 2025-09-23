defmodule CashFlowApiWeb.FundingController do
  @moduledoc """
  資金調達管理のためのRESTful APIコントローラー。
  """

  use CashFlowApiWeb, :controller

  alias CashFlowApi.Financing.{Financings, Funding, RepaymentSchedule}
  alias CashFlowApi.Auth.Policy
  alias CashFlowApiWeb.ErrorHelpers

  action_fallback CashFlowApiWeb.FallbackController

  @doc """
  資金調達一覧を取得する。

  ## Query Parameters
  - `filter[type]` - 資金調達タイプでフィルタ
  - `filter[source]` - 調達元でフィルタ（部分一致）
  - `filter[status]` - ステータスでフィルタ
  - `filter[date_from]` - 開始日でフィルタ
  - `filter[date_to]` - 終了日でフィルタ
  - `filter[amount_gte]` - 最小金額でフィルタ
  - `filter[amount_lte]` - 最大金額でフィルタ
  - `filter[project_id]` - プロジェクトIDでフィルタ
  - `sort` - ソート条件（例: `-date,amount`）
  - `page[size]` - ページサイズ
  - `page[cursor]` - カーソル
  """
  def index(conn, params) do
    with :ok <- Policy.authorize(conn, :read, :fundings) do
      filters = extract_filters(params)
      sort = Map.get(params, "sort", "-date")
      page_params = extract_page_params(params)
      
      case Financings.list_fundings(
        filters: filters,
        sort: sort,
        page: page_params,
        preload: [:project]
      ) do
        {:ok, result} ->
          conn
          |> put_status(:ok)
          |> render(:index, fundings: result.data, meta: result.meta)
          
        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  指定したIDの資金調達を取得する。
  """
  def show(conn, %{"id" => id}) do
    with :ok <- Policy.authorize(conn, :read, :fundings),
         {:ok, funding} <- Financings.get_funding(id, preload: [:project]) do
      render(conn, :show, funding: funding)
    end
  end

  @doc """
  新規資金調達を作成する。
  """
  def create(conn, %{"funding" => funding_params}) do
    with :ok <- Policy.authorize(conn, :create, :fundings),
         {:ok, funding} <- Financings.create_funding(funding_params) do
      {:ok, funding} = Financings.get_funding(funding.id, preload: [:project])
      
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/v1/fundings/#{funding.id}")
      |> render(:show, funding: funding)
    end
  end

  @doc """
  既存の資金調達を更新する。
  """
  def update(conn, %{"id" => id, "funding" => funding_params}) do
    with :ok <- Policy.authorize(conn, :update, :fundings),
         {:ok, funding} <- Financings.get_funding(id),
         {:ok, updated_funding} <- Financings.update_funding(funding, funding_params) do
      {:ok, updated_funding} = Financings.get_funding(updated_funding.id, preload: [:project])
      render(conn, :show, funding: updated_funding)
    end
  end

  @doc """
  資金調達を削除する。
  """
  def delete(conn, %{"id" => id}) do
    with :ok <- Policy.authorize(conn, :delete, :fundings),
         {:ok, funding} <- Financings.get_funding(id),
         {:ok, _funding} <- Financings.delete_funding(funding) do
      send_resp(conn, :no_content, "")
    end
  end

  @doc """
  資金調達の返済スケジュールを取得する。
  
  ローンタイプの資金調達に対してのみ有効。
  """
  def repayment_schedule(conn, %{"id" => id}) do
    with :ok <- Policy.authorize(conn, :read, :fundings),
         {:ok, funding} <- Financings.get_funding(id),
         :ok <- validate_loan_type(funding),
         {:ok, schedule} <- calculate_schedule(funding) do
      conn
      |> put_status(:ok)
      |> render(:repayment_schedule, schedule: schedule, funding: funding)
    end
  end

  @doc """
  資金調達のステータスを更新する。
  """
  def update_status(conn, %{"id" => id, "status" => status}) do
    with :ok <- Policy.authorize(conn, :update, :fundings),
         {:ok, funding} <- Financings.get_funding(id),
         :ok <- validate_status(status),
         {:ok, updated_funding} <- Financings.update_funding_status(funding, status) do
      {:ok, updated_funding} = Financings.get_funding(updated_funding.id, preload: [:project])
      render(conn, :show, funding: updated_funding)
    end
  end

  @doc """
  資金調達の統計情報を取得する。
  """
  def stats(conn, params) do
    with :ok <- Policy.authorize(conn, :read, :fundings) do
      from_date = Map.get(params, "from")
      to_date = Map.get(params, "to")
      
      opts = []
      opts = if from_date, do: [{:from, from_date} | opts], else: opts
      opts = if to_date, do: [{:to, to_date} | opts], else: opts
      
      {:ok, total_funding} = Financings.calculate_total_funding(opts ++ [status: :received])
      {:ok, monthly_repayments} = Financings.calculate_monthly_repayments()
      
      stats = %{
        total_funding: total_funding,
        monthly_repayments: monthly_repayments
      }
      
      conn
      |> put_status(:ok)
      |> render(:stats, stats: stats)
    end
  end

  # Private functions

  defp extract_filters(params) do
    filter_params = Map.get(params, "filter", %{})
    
    %{}
    |> maybe_add_filter(filter_params, "type")
    |> maybe_add_filter(filter_params, "source")
    |> maybe_add_filter(filter_params, "status")
    |> maybe_add_filter(filter_params, "date_from")
    |> maybe_add_filter(filter_params, "date_to")
    |> maybe_add_filter(filter_params, "amount_gte")
    |> maybe_add_filter(filter_params, "amount_lte")
    |> maybe_add_filter(filter_params, "project_id")
  end

  defp maybe_add_filter(filters, params, key) do
    case Map.get(params, key) do
      nil -> filters
      "" -> filters
      value -> Map.put(filters, key, value)
    end
  end

  defp extract_page_params(params) do
    page_params = Map.get(params, "page", %{})
    size = Map.get(page_params, "size", "20") |> String.to_integer()
    cursor = Map.get(page_params, "cursor")
    number = Map.get(page_params, "number", "1") |> String.to_integer()
    
    {number, size, cursor}
  end

  defp validate_loan_type(%Funding{type: :loan}), do: :ok
  defp validate_loan_type(_) do
    {:error, :not_loan_type}
  end

  defp validate_status(status) when status in ["received", "pending", "planned"] do
    :ok
  end
  defp validate_status(_) do
    {:error, :invalid_status}
  end

  defp calculate_schedule(%Funding{} = funding) do
    with {:ok, principal} <- validate_decimal(funding.amount),
         {:ok, rate} <- validate_decimal(funding.interest_rate),
         {:ok, period} <- validate_integer(funding.repayment_period),
         {:ok, date} <- validate_date(funding.date) do
      RepaymentSchedule.calculate(principal, rate, period, date)
    end
  end

  defp validate_decimal(nil), do: {:error, :missing_value}
  defp validate_decimal(value) when is_struct(value, Decimal), do: {:ok, value}
  defp validate_decimal(_), do: {:error, :invalid_decimal}

  defp validate_integer(nil), do: {:error, :missing_value}
  defp validate_integer(value) when is_integer(value), do: {:ok, value}
  defp validate_integer(_), do: {:error, :invalid_integer}

  defp validate_date(nil), do: {:error, :missing_date}
  defp validate_date(%Date{} = date), do: {:ok, date}
  defp validate_date(_), do: {:error, :invalid_date}
end
