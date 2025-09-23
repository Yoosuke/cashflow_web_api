defmodule CashFlowApi.Expenses.Expenses do
  @moduledoc """
  経費管理のためのコンテキストモジュール。
  
  経費（Expense）と配賦（ExpenseAllocation）に関する
  ビジネスロジックとデータアクセスを提供します。
  """

  import Ecto.Query, warn: false
  
  alias CashFlowApi.Core.Repo
  alias CashFlowApi.Core.Pagination
  alias CashFlowApi.Expenses.{Expense, ExpenseAllocation, ExpenseQuery}
  alias Decimal

  @type expense_attrs :: %{
          optional(:name) => String.t(),
          optional(:category) => atom() | String.t(),
          optional(:amount) => Decimal.t() | String.t() | number(),
          optional(:description) => String.t(),
          optional(:is_reducible) => boolean(),
          optional(:reduction_potential) => integer(),
          optional(:priority) => atom() | String.t(),
          optional(:frequency) => atom() | String.t(),
          optional(:vendor) => String.t(),
          optional(:contract_end_date) => Date.t() | String.t(),
          optional(:notes) => String.t(),
          optional(:is_essential) => boolean(),
          optional(:start_date) => Date.t() | String.t(),
          optional(:end_date) => Date.t() | String.t()
        }

  @type allocation_attrs :: %{
          required(:project_id) => String.t(),
          required(:ratio) => Decimal.t() | String.t() | number(),
          optional(:notes) => String.t()
        }

  @doc """
  経費の一覧を取得する。

  ## オプション
  - `:filters` - フィルタ条件
  - `:sort` - ソート条件
  - `:page` - ページネーション設定
  - `:preload` - プリロードする関連

  ## Examples

      iex> list_expenses(filters: %{category: "fixed"}, sort: "-amount")
      {:ok, %{data: [%Expense{}, ...], meta: %{...}}}

  """
  @spec list_expenses(keyword()) :: {:ok, map()} | {:error, term()}
  def list_expenses(opts \\ []) do
    filters = Keyword.get(opts, :filters, %{})
    sort = Keyword.get(opts, :sort, "-updated_at")
    page_opts = Keyword.get(opts, :page, {1, 20, nil})
    preload = Keyword.get(opts, :preload, [])

    query =
      ExpenseQuery.base_query()
      |> ExpenseQuery.filter(filters)
      |> ExpenseQuery.sort(sort)
      |> ExpenseQuery.apply_preload(preload)

    with {:ok, paginated} <- Pagination.paginate(query, page_opts, Repo) do
      {:ok, paginated}
    end
  end

  @doc """
  IDを指定して経費を取得する。

  ## Examples

      iex> get_expense("123e4567-e89b-12d3-a456-426614174000")
      {:ok, %Expense{}}

      iex> get_expense("invalid-id")
      {:error, :not_found}

  """
  @spec get_expense(String.t(), keyword()) :: {:ok, Expense.t()} | {:error, :not_found}
  def get_expense(id, opts \\ []) do
    preload = Keyword.get(opts, :preload, [])
    
    query = 
      ExpenseQuery.base_query()
      |> ExpenseQuery.by_id(id)
      |> ExpenseQuery.apply_preload(preload)

    case Repo.one(query) do
      nil -> {:error, :not_found}
      expense -> {:ok, expense}
    end
  end

  @doc """
  新規経費を作成する。

  ## Examples

      iex> create_expense(%{
      ...>   name: "AWS利用料",
      ...>   category: "variable",
      ...>   amount: "50000",
      ...>   frequency: "monthly"
      ...> })
      {:ok, %Expense{}}

  """
  @spec create_expense(expense_attrs()) :: {:ok, Expense.t()} | {:error, Ecto.Changeset.t()}
  def create_expense(attrs \\ %{}) do
    %Expense{}
    |> Expense.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  既存の経費を更新する。

  ## Examples

      iex> update_expense(expense, %{amount: "60000"})
      {:ok, %Expense{}}

  """
  @spec update_expense(Expense.t(), expense_attrs()) :: {:ok, Expense.t()} | {:error, Ecto.Changeset.t()}
  def update_expense(%Expense{} = expense, attrs) do
    expense
    |> Expense.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  経費を削除する。

  ## Examples

      iex> delete_expense(expense)
      {:ok, %Expense{}}

  """
  @spec delete_expense(Expense.t()) :: {:ok, Expense.t()} | {:error, Ecto.Changeset.t()}
  def delete_expense(%Expense{} = expense) do
    Repo.delete(expense)
  end

  @doc """
  経費に配賦を追加する。

  ## Examples

      iex> create_allocations(expense, [
      ...>   %{project_id: "project1", ratio: "60"},
      ...>   %{project_id: "project2", ratio: "40"}
      ...> ])
      {:ok, [%ExpenseAllocation{}, %ExpenseAllocation{}]}

  """
  @spec create_allocations(Expense.t(), [allocation_attrs()]) :: 
    {:ok, [ExpenseAllocation.t()]} | {:error, term()}
  def create_allocations(%Expense{} = expense, allocations_attrs) do
    # 既存の配賦を削除
    delete_allocations(expense)
    
    # 比率の合計を検証
    case validate_total_ratio(allocations_attrs) do
      :ok ->
        results = 
          Enum.map(allocations_attrs, fn attrs ->
            attrs
            |> Map.put(:expense_id, expense.id)
            |> create_allocation()
          end)
        
        # すべて成功したか確認
        case Enum.find(results, fn
          {:error, _} -> true
          _ -> false
        end) do
          nil ->
            allocations = Enum.map(results, fn {:ok, alloc} -> alloc end)
            {:ok, allocations}
          error ->
            # エラーがあれば作成したものをロールバック
            Enum.each(results, fn
              {:ok, alloc} -> Repo.delete(alloc)
              _ -> nil
            end)
            error
        end
        
      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  単一の配賦を作成する。
  """
  @spec create_allocation(map()) :: {:ok, ExpenseAllocation.t()} | {:error, Ecto.Changeset.t()}
  def create_allocation(attrs) do
    %ExpenseAllocation{}
    |> ExpenseAllocation.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  経費の配賦を削除する。
  """
  @spec delete_allocations(Expense.t()) :: {integer(), nil | [term()]}
  def delete_allocations(%Expense{id: expense_id}) do
    from(a in ExpenseAllocation, where: a.expense_id == ^expense_id)
    |> Repo.delete_all()
  end

  # 配賦の合計比率を検証する。
  @spec validate_total_ratio([map()]) :: :ok | {:error, :ratio_exceeds_100}
  defp validate_total_ratio(allocations_attrs) do
    total = 
      allocations_attrs
      |> Enum.map(fn attrs ->
        case attrs[:ratio] || attrs["ratio"] do
          nil -> Decimal.new(0)
          ratio when is_binary(ratio) -> 
            case Decimal.parse(ratio) do
              {decimal, _} -> decimal
              _ -> Decimal.new(0)
            end
          ratio when is_number(ratio) -> Decimal.new(ratio)
          %Decimal{} = ratio -> ratio
        end
      end)
      |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
    
    if Decimal.compare(total, Decimal.new(100)) == :gt do
      {:error, :ratio_exceeds_100}
    else
      :ok
    end
  end

  @doc """
  経費の配賦を取得する。
  """
  @spec get_allocations(Expense.t()) :: {:ok, [ExpenseAllocation.t()]}
  def get_allocations(%Expense{id: expense_id}) do
    allocations = 
      from(a in ExpenseAllocation,
        where: a.expense_id == ^expense_id,
        preload: [:project]
      )
      |> Repo.all()
    
    {:ok, allocations}
  end

  @doc """
  月次経費合計を計算する。

  ## Options
  - `:category` - カテゴリでフィルタ
  - `:is_essential` - 必須フラグでフィルタ
  - `:month` - 対象月（デフォルト: 現在月）

  ## Examples

      iex> calculate_monthly_total(category: "fixed")
      {:ok, #Decimal<150000>}

  """
  @spec calculate_monthly_total(keyword()) :: {:ok, Decimal.t()}
  def calculate_monthly_total(opts \\ []) do
    category = Keyword.get(opts, :category)
    is_essential = Keyword.get(opts, :is_essential)

    query = from(e in Expense)

    query = if category, do: where(query, [e], e.category == ^category), else: query
    query = if not is_nil(is_essential), do: where(query, [e], e.is_essential == ^is_essential), else: query

    expenses = Repo.all(query)
    
    # 月額換算して合計
    total = 
      expenses
      |> Enum.map(&Expense.calculate_monthly_amount/1)
      |> Enum.reduce(Decimal.new(0), &Decimal.add/2)

    {:ok, total}
  end

  @doc """
  年間経費合計を計算する。

  ## Options
  - `:category` - カテゴリでフィルタ
  - `:is_reducible` - 削減可能フラグでフィルタ

  ## Examples

      iex> calculate_yearly_total(is_reducible: true)
      {:ok, #Decimal<600000>}

  """
  @spec calculate_yearly_total(keyword()) :: {:ok, Decimal.t()}
  def calculate_yearly_total(opts \\ []) do
    category = Keyword.get(opts, :category)
    is_reducible = Keyword.get(opts, :is_reducible)

    query = from(e in Expense)

    query = if category, do: where(query, [e], e.category == ^category), else: query
    query = if not is_nil(is_reducible), do: where(query, [e], e.is_reducible == ^is_reducible), else: query

    expenses = Repo.all(query)
    
    # 年額換算して合計
    total = 
      expenses
      |> Enum.map(&Expense.calculate_yearly_amount/1)
      |> Enum.reduce(Decimal.new(0), &Decimal.add/2)

    {:ok, total}
  end

  @doc """
  削減可能額を計算する。

  削減可能な経費の削減ポテンシャルを考慮して、
  削減可能な金額の合計を計算する。

  ## Examples

      iex> calculate_reduction_potential()
      {:ok, %{
        monthly: #Decimal<30000>,
        yearly: #Decimal<360000>,
        expenses: [...]
      }}

  """
  @spec calculate_reduction_potential() :: {:ok, map()}
  def calculate_reduction_potential do
    reducible_expenses = 
      from(e in Expense,
        where: e.is_reducible == true,
        where: e.reduction_potential > 0
      )
      |> Repo.all()
    
    monthly_reduction = 
      reducible_expenses
      |> Enum.map(fn expense ->
        monthly = Expense.calculate_monthly_amount(expense)
        ratio = Decimal.div(Decimal.new(expense.reduction_potential), Decimal.new(100))
        Decimal.mult(monthly, ratio)
      end)
      |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
      |> Decimal.round(2)
    
    yearly_reduction = Decimal.mult(monthly_reduction, Decimal.new(12))
    
    {:ok, %{
      monthly: monthly_reduction,
      yearly: yearly_reduction,
      expenses: reducible_expenses
    }}
  end

  @doc """
  契約終了予定の経費を取得する。

  ## Options
  - `:days` - 何日以内に終了するか（デフォルト: 30）

  ## Examples

      iex> get_expiring_contracts(days: 60)
      {:ok, [%Expense{}, ...]}

  """
  @spec get_expiring_contracts(keyword()) :: {:ok, [Expense.t()]}
  def get_expiring_contracts(opts \\ []) do
    days = Keyword.get(opts, :days, 30)
    cutoff_date = Date.add(Date.utc_today(), days)
    
    expenses = 
      from(e in Expense,
        where: not is_nil(e.contract_end_date),
        where: e.contract_end_date <= ^cutoff_date,
        order_by: [asc: e.contract_end_date]
      )
      |> Repo.all()
    
    {:ok, expenses}
  end

  @doc """
  経費の変更セットを作成する（バリデーション確認用）。

  ## Examples

      iex> change_expense(expense, %{amount: "60000"})
      #Ecto.Changeset<...>

  """
  @spec change_expense(Expense.t(), map()) :: Ecto.Changeset.t()
  def change_expense(%Expense{} = expense, attrs \\ %{}) do
    Expense.changeset(expense, attrs)
  end

  @doc """
  経費最適化の提案を生成する。
  
  削減可能な経費、契約見直し候補、
  配賦最適化などの提案を生成する。

  ## Examples

      iex> generate_optimization_suggestions()
      {:ok, %{
        reducible: [...],
        expiring: [...],
        unallocated: [...],
        suggestions: [...]
      }}

  """
  @spec generate_optimization_suggestions() :: {:ok, map()}
  def generate_optimization_suggestions do
    # 削減可能な経費
    {:ok, reduction_data} = calculate_reduction_potential()
    
    # 契約終了予定
    {:ok, expiring} = get_expiring_contracts(days: 90)
    
    # 配賦されていない経費
    unallocated = 
      from(e in Expense,
        left_join: a in ExpenseAllocation, on: a.expense_id == e.id,
        where: is_nil(a.id),
        where: e.category == :project_specific
      )
      |> Repo.all()
    
    # 提案を生成
    suggestions = generate_suggestions(reduction_data, expiring, unallocated)
    
    {:ok, %{
      reducible: reduction_data.expenses,
      expiring: expiring,
      unallocated: unallocated,
      suggestions: suggestions,
      potential_savings: %{
        monthly: reduction_data.monthly,
        yearly: reduction_data.yearly
      }
    }}
  end

  defp generate_suggestions(reduction_data, expiring, unallocated) do
    suggestions = []
    
    # 削減可能額が大きい経費
    high_reduction = 
      reduction_data.expenses
      |> Enum.filter(&(&1.reduction_potential >= 30))
      |> Enum.map(fn expense ->
        %{
          type: :high_reduction_potential,
          expense_id: expense.id,
          expense_name: expense.name,
          message: "#{expense.name}は#{expense.reduction_potential}%の削減が可能です",
          priority: :high
        }
      end)
    
    # 契約終了が近い経費
    expiring_soon = 
      expiring
      |> Enum.take(5)
      |> Enum.map(fn expense ->
        days_until = Date.diff(expense.contract_end_date, Date.utc_today())
        %{
          type: :contract_expiring,
          expense_id: expense.id,
          expense_name: expense.name,
          message: "#{expense.name}の契約が#{days_until}日後に終了します。更新または見直しを検討してください",
          priority: if(days_until <= 30, do: :high, else: :medium)
        }
      end)
    
    # 配賦されていないプロジェクト固有経費
    unallocated_suggestions = 
      unallocated
      |> Enum.take(5)
      |> Enum.map(fn expense ->
        %{
          type: :unallocated,
          expense_id: expense.id,
          expense_name: expense.name,
          message: "#{expense.name}はプロジェクト固有経費ですが、配賦が設定されていません",
          priority: :medium
        }
      end)
    
    suggestions ++ high_reduction ++ expiring_soon ++ unallocated_suggestions
  end
end
