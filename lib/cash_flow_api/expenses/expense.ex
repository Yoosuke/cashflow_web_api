defmodule CashFlowApi.Expenses.Expense do
  @moduledoc """
  経費を表すスキーマ。

  ## フィールド
  - `name` - 経費名
  - `category` - カテゴリ (fixed/variable/project_specific)
  - `amount` - 金額
  - `description` - 説明
  - `is_reducible` - 削減可能フラグ
  - `reduction_potential` - 削減可能性 (0-100%)
  - `priority` - 優先度 (high/medium/low)
  - `frequency` - 頻度 (monthly/quarterly/yearly/one_time)
  - `vendor` - ベンダー名
  - `contract_end_date` - 契約終了日
  - `notes` - 備考
  - `is_essential` - 必須フラグ
  - `start_date` - 開始日
  - `end_date` - 終了日
  """

  use Ecto.Schema
  import Ecto.Changeset
  alias Decimal

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          name: String.t(),
          category: atom(),
          amount: Decimal.t(),
          description: String.t() | nil,
          is_reducible: boolean(),
          reduction_potential: integer(),
          priority: atom(),
          frequency: atom(),
          vendor: String.t() | nil,
          contract_end_date: Date.t() | nil,
          notes: String.t() | nil,
          is_essential: boolean(),
          start_date: Date.t() | nil,
          end_date: Date.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "expenses" do
    field :name, :string
    field :category, Ecto.Enum, values: [:fixed, :variable, :project_specific]
    field :amount, :decimal
    field :description, :string
    field :is_reducible, :boolean, default: false
    field :reduction_potential, :integer, default: 0
    field :priority, Ecto.Enum, values: [:high, :medium, :low], default: :medium
    field :frequency, Ecto.Enum, values: [:monthly, :quarterly, :yearly, :one_time], default: :monthly
    field :vendor, :string
    field :contract_end_date, :date
    field :notes, :string
    field :is_essential, :boolean, default: true
    field :start_date, :date
    field :end_date, :date

    has_many :allocations, CashFlowApi.Expenses.ExpenseAllocation
    
    timestamps()
  end

  @required_fields ~w(name category amount frequency)a
  @optional_fields ~w(description is_reducible reduction_potential priority vendor contract_end_date notes is_essential start_date end_date)a

  @doc """
  Expense changeset を生成する。

  ## Examples

      iex> changeset(%Expense{}, %{
      ...>   name: "AWS利用料",
      ...>   category: :variable,
      ...>   amount: "50000",
      ...>   frequency: :monthly
      ...> })
      #Ecto.Changeset<...>

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(expense, attrs) do
    expense
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:amount, greater_than: 0)
    |> validate_number(:reduction_potential, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_reducible()
    |> validate_dates()
    |> validate_frequency_dates()
  end

  # 削減可能な場合は削減可能性を設定
  defp validate_reducible(changeset) do
    is_reducible = get_field(changeset, :is_reducible)
    
    if is_reducible do
      reduction_potential = get_field(changeset, :reduction_potential)
      
      if reduction_potential == 0 or is_nil(reduction_potential) do
        add_error(changeset, :reduction_potential, 
          "must be greater than 0 when expense is reducible")
      else
        changeset
      end
    else
      # 削減不可の場合、削減可能性は0に設定
      put_change(changeset, :reduction_potential, 0)
    end
  end

  # 終了日は開始日以降
  defp validate_dates(changeset) do
    start_date = get_field(changeset, :start_date)
    end_date = get_field(changeset, :end_date)
    
    if start_date && end_date do
      case Date.compare(end_date, start_date) do
        :lt ->
          add_error(changeset, :end_date, "must be after or equal to start_date")
        _ ->
          changeset
      end
    else
      changeset
    end
  end

  # 定期的な経費の場合、開始日を推奨
  defp validate_frequency_dates(changeset) do
    frequency = get_field(changeset, :frequency)
    start_date = get_field(changeset, :start_date)
    
    if frequency in [:monthly, :quarterly, :yearly] && is_nil(start_date) do
      # 警告として記録（エラーにはしない）
      changeset
      # 将来的に警告メッセージを追加する場合はここに
    else
      changeset
    end
  end

  @doc """
  月額換算金額を計算する。

  ## Examples

      iex> calculate_monthly_amount(%Expense{amount: Decimal.new("120000"), frequency: :yearly})
      #Decimal<10000>

  """
  @spec calculate_monthly_amount(t()) :: Decimal.t()
  def calculate_monthly_amount(%__MODULE__{amount: amount, frequency: frequency}) do
    case frequency do
      :monthly ->
        amount
      :quarterly ->
        Decimal.div(amount, Decimal.new(3))
      :yearly ->
        Decimal.div(amount, Decimal.new(12))
      :one_time ->
        # 一時的な経費は月額換算しない（または期間で割る）
        Decimal.new(0)
    end
    |> Decimal.round(2)
  end

  @doc """
  年額換算金額を計算する。

  ## Examples

      iex> calculate_yearly_amount(%Expense{amount: Decimal.new("10000"), frequency: :monthly})
      #Decimal<120000>

  """
  @spec calculate_yearly_amount(t()) :: Decimal.t()
  def calculate_yearly_amount(%__MODULE__{amount: amount, frequency: frequency}) do
    case frequency do
      :monthly ->
        Decimal.mult(amount, Decimal.new(12))
      :quarterly ->
        Decimal.mult(amount, Decimal.new(4))
      :yearly ->
        amount
      :one_time ->
        # 一時的な経費はそのまま
        amount
    end
    |> Decimal.round(2)
  end

  @doc """
  特定の期間の経費を計算する。

  ## Parameters
  - `expense` - 経費
  - `from_date` - 開始日
  - `to_date` - 終了日

  ## Examples

      iex> calculate_amount_for_period(
      ...>   %Expense{amount: Decimal.new("10000"), frequency: :monthly},
      ...>   ~D[2025-01-01],
      ...>   ~D[2025-03-31]
      ...> )
      #Decimal<30000>

  """
  @spec calculate_amount_for_period(t(), Date.t(), Date.t()) :: Decimal.t()
  def calculate_amount_for_period(%__MODULE__{} = expense, from_date, to_date) do
    # 経費の有効期間を確認
    expense_start = expense.start_date || from_date
    expense_end = expense.end_date || to_date
    
    # 期間が重複しない場合は0
    if Date.compare(expense_end, from_date) == :lt or
       Date.compare(expense_start, to_date) == :gt do
      Decimal.new(0)
    else
      # 重複期間を計算
      actual_start = max_date(expense_start, from_date)
      actual_end = min_date(expense_end, to_date)
      
      # 期間の月数を計算（簡易版）
      months = months_between(actual_start, actual_end)
      
      case expense.frequency do
        :monthly ->
          Decimal.mult(expense.amount, Decimal.new(months))
        :quarterly ->
          quarters = Float.ceil(months / 3) |> trunc()
          Decimal.mult(expense.amount, Decimal.new(quarters))
        :yearly ->
          years = Float.ceil(months / 12) |> trunc()
          Decimal.mult(expense.amount, Decimal.new(years))
        :one_time ->
          # 一時的な経費は期間内に発生日があれば計上
          if expense.start_date && 
             Date.compare(expense.start_date, actual_start) != :lt &&
             Date.compare(expense.start_date, actual_end) != :gt do
            expense.amount
          else
            Decimal.new(0)
          end
      end
    end
    |> Decimal.round(2)
  end

  defp max_date(date1, date2) do
    case Date.compare(date1, date2) do
      :gt -> date1
      _ -> date2
    end
  end

  defp min_date(date1, date2) do
    case Date.compare(date1, date2) do
      :lt -> date1
      _ -> date2
    end
  end

  defp months_between(start_date, end_date) do
    # 簡易的な月数計算
    days = Date.diff(end_date, start_date) + 1
    Float.ceil(days / 30) |> trunc()
  end
end
