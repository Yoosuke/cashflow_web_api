defmodule CashFlowApiWeb.ExpenseController do
  @moduledoc """
  経費管理のためのRESTful APIコントローラー。
  """

  use CashFlowApiWeb, :controller

  alias CashFlowApi.Expenses.{Expenses, Expense}
  alias CashFlowApi.Auth.Policy
  alias CashFlowApiWeb.ErrorHelpers

  action_fallback CashFlowApiWeb.FallbackController

  @doc """
  経費一覧を取得する。

  ## Query Parameters
  - `filter[name]` - 経費名でフィルタ（部分一致）
  - `filter[category]` - カテゴリでフィルタ
  - `filter[vendor]` - ベンダー名でフィルタ（部分一致）
  - `filter[frequency]` - 頻度でフィルタ
  - `filter[priority]` - 優先度でフィルタ
  - `filter[is_essential]` - 必須フラグでフィルタ
  - `filter[is_reducible]` - 削減可能フラグでフィルタ
  - `filter[amount_gte]` - 最小金額でフィルタ
  - `filter[amount_lte]` - 最大金額でフィルタ
  - `sort` - ソート条件（例: `-amount,name`）
  - `page[size]` - ページサイズ
  - `page[cursor]` - カーソル
  """
  def index(conn, params) do
    with :ok <- Policy.authorize(conn, :read, :expenses) do
      filters = extract_filters(params)
      sort = Map.get(params, "sort", "-updated_at")
      page_params = extract_page_params(params)
      
      case Expenses.list_expenses(
        filters: filters,
        sort: sort,
        page: page_params,
        preload: [:allocations]
      ) do
        {:ok, result} ->
          conn
          |> put_status(:ok)
          |> render(:index, expenses: result.data, meta: result.meta)
          
        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  指定したIDの経費を取得する。
  """
  def show(conn, %{"id" => id}) do
    with :ok <- Policy.authorize(conn, :read, :expenses),
         {:ok, expense} <- Expenses.get_expense(id, preload: [:allocations]) do
      render(conn, :show, expense: expense)
    end
  end

  @doc """
  新規経費を作成する。
  """
  def create(conn, %{"expense" => expense_params}) do
    with :ok <- Policy.authorize(conn, :create, :expenses),
         {:ok, expense} <- Expenses.create_expense(expense_params) do
      {:ok, expense} = Expenses.get_expense(expense.id, preload: [:allocations])
      
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/v1/expenses/#{expense.id}")
      |> render(:show, expense: expense)
    end
  end

  @doc """
  既存の経費を更新する。
  """
  def update(conn, %{"id" => id, "expense" => expense_params}) do
    with :ok <- Policy.authorize(conn, :update, :expenses),
         {:ok, expense} <- Expenses.get_expense(id),
         {:ok, updated_expense} <- Expenses.update_expense(expense, expense_params) do
      {:ok, updated_expense} = Expenses.get_expense(updated_expense.id, preload: [:allocations])
      render(conn, :show, expense: updated_expense)
    end
  end

  @doc """
  経費を削除する。
  """
  def delete(conn, %{"id" => id}) do
    with :ok <- Policy.authorize(conn, :delete, :expenses),
         {:ok, expense} <- Expenses.get_expense(id),
         {:ok, _expense} <- Expenses.delete_expense(expense) do
      send_resp(conn, :no_content, "")
    end
  end

  @doc """
  経費の配賦を作成・更新する。
  
  複数のプロジェクトへの配賦比率を設定する。
  """
  def create_allocations(conn, %{"expense_id" => expense_id, "allocations" => allocations_params}) do
    with :ok <- Policy.authorize(conn, :update, :expenses),
         {:ok, expense} <- Expenses.get_expense(expense_id),
         {:ok, allocations} <- Expenses.create_allocations(expense, allocations_params) do
      conn
      |> put_status(:ok)
      |> render(:allocations, allocations: allocations)
    else
      {:error, :ratio_exceeds_100} ->
        {:error, :unprocessable_entity, "Total allocation ratio cannot exceed 100%"}
      error ->
        error
    end
  end

  @doc """
  経費の配賦を取得する。
  """
  def get_allocations(conn, %{"expense_id" => expense_id}) do
    with :ok <- Policy.authorize(conn, :read, :expenses),
         {:ok, expense} <- Expenses.get_expense(expense_id),
         {:ok, allocations} <- Expenses.get_allocations(expense) do
      conn
      |> put_status(:ok)
      |> render(:allocations, allocations: allocations)
    end
  end

  @doc """
  月次経費サマリーを取得する。
  """
  def monthly_summary(conn, params) do
    with :ok <- Policy.authorize(conn, :read, :expenses) do
      category = Map.get(params, "category")
      
      opts = []
      opts = if category, do: [{:category, String.to_atom(category)} | opts], else: opts
      
      {:ok, monthly_total} = Expenses.calculate_monthly_total(opts)
      {:ok, yearly_total} = Expenses.calculate_yearly_total(opts)
      {:ok, reduction_potential} = Expenses.calculate_reduction_potential()
      
      summary = %{
        monthly_total: monthly_total,
        yearly_total: yearly_total,
        reduction_potential: reduction_potential
      }
      
      conn
      |> put_status(:ok)
      |> render(:summary, summary: summary)
    end
  end

  @doc """
  経費最適化の提案を取得する。
  """
  def optimization_suggestions(conn, _params) do
    with :ok <- Policy.authorize(conn, :read, :expenses) do
      {:ok, suggestions} = Expenses.generate_optimization_suggestions()
      
      conn
      |> put_status(:ok)
      |> render(:optimization, suggestions: suggestions)
    end
  end

  @doc """
  契約終了予定の経費を取得する。
  """
  def expiring_contracts(conn, params) do
    with :ok <- Policy.authorize(conn, :read, :expenses) do
      days = Map.get(params, "days", "30") |> String.to_integer()
      
      {:ok, expenses} = Expenses.get_expiring_contracts(days: days)
      
      conn
      |> put_status(:ok)
      |> render(:index, expenses: expenses, meta: %{total: length(expenses)})
    end
  end

  # Private functions

  defp extract_filters(params) do
    filter_params = Map.get(params, "filter", %{})
    
    %{}
    |> maybe_add_filter(filter_params, "name")
    |> maybe_add_filter(filter_params, "category")
    |> maybe_add_filter(filter_params, "vendor")
    |> maybe_add_filter(filter_params, "frequency")
    |> maybe_add_filter(filter_params, "priority")
    |> maybe_add_filter(filter_params, "is_essential")
    |> maybe_add_filter(filter_params, "is_reducible")
    |> maybe_add_filter(filter_params, "amount_gte")
    |> maybe_add_filter(filter_params, "amount_lte")
    |> maybe_add_filter(filter_params, "start_date_from")
    |> maybe_add_filter(filter_params, "start_date_to")
    |> maybe_add_filter(filter_params, "contract_end_date_from")
    |> maybe_add_filter(filter_params, "contract_end_date_to")
    |> maybe_add_filter(filter_params, "reduction_potential_gte")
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
end
