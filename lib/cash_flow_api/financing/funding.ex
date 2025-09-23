defmodule CashFlowApi.Financing.Funding do
  @moduledoc """
  資金調達を表すスキーマ。

  ## フィールド
  - `type` - 資金調達タイプ (investment/loan/grant/subsidy)
  - `source` - 調達元
  - `amount` - 調達金額
  - `date` - 調達日
  - `status` - ステータス (received/pending/planned)
  - `interest_rate` - 利率 (loan タイプの場合)
  - `repayment_period` - 返済期間月数 (loan タイプの場合)
  - `monthly_payment` - 月次返済額 (loan タイプの場合に自動計算)
  - `due_date` - 返済期限
  - `conditions` - 条件
  - `notes` - 備考
  - `project_id` - 紐付けプロジェクト（オプション）
  """

  use Ecto.Schema
  import Ecto.Changeset
  alias Decimal

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          type: atom(),
          source: String.t(),
          amount: Decimal.t(),
          date: Date.t(),
          status: atom(),
          interest_rate: Decimal.t() | nil,
          repayment_period: integer() | nil,
          monthly_payment: Decimal.t() | nil,
          due_date: Date.t() | nil,
          conditions: String.t() | nil,
          notes: String.t() | nil,
          project_id: Ecto.UUID.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "fundings" do
    field :type, Ecto.Enum, values: [:investment, :loan, :grant, :subsidy]
    field :source, :string
    field :amount, :decimal
    field :date, :date
    field :status, Ecto.Enum, values: [:received, :pending, :planned], default: :planned
    field :interest_rate, :decimal
    field :repayment_period, :integer
    field :monthly_payment, :decimal
    field :due_date, :date
    field :conditions, :string
    field :notes, :string

    belongs_to :project, CashFlowApi.Projects.Project

    timestamps()
  end

  @required_fields ~w(type source amount date status)a
  @optional_fields ~w(interest_rate repayment_period monthly_payment due_date conditions notes project_id)a

  @doc """
  Funding changeset を生成する。

  ## Examples

      iex> changeset(%Funding{}, %{
      ...>   type: :loan,
      ...>   source: "A銀行",
      ...>   amount: "1000000",
      ...>   date: ~D[2025-10-01],
      ...>   status: :received,
      ...>   interest_rate: "3.5",
      ...>   repayment_period: 12
      ...> })
      #Ecto.Changeset<...>

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(funding, attrs) do
    funding
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:amount, greater_than: 0)
    |> validate_number(:interest_rate, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:repayment_period, greater_than: 0)
    |> validate_number(:monthly_payment, greater_than: 0)
    |> validate_loan_fields()
    |> calculate_monthly_payment()
    |> calculate_due_date()
  end

  # loan タイプの場合、利率と返済期間が必須
  defp validate_loan_fields(changeset) do
    case get_field(changeset, :type) do
      :loan ->
        changeset
        |> validate_required([:interest_rate, :repayment_period])

      _ ->
        changeset
    end
  end

  # 月次返済額を自動計算（元利均等返済）
  defp calculate_monthly_payment(changeset) do
    type = get_field(changeset, :type)
    
    if type == :loan do
      amount = get_field(changeset, :amount)
      rate = get_field(changeset, :interest_rate)
      period = get_field(changeset, :repayment_period)
      
      if amount && rate && period do
        monthly_payment = calculate_payment(amount, rate, period)
        put_change(changeset, :monthly_payment, monthly_payment)
      else
        changeset
      end
    else
      changeset
    end
  end

  # 返済期限を自動計算
  defp calculate_due_date(changeset) do
    type = get_field(changeset, :type)
    
    if type == :loan do
      date = get_field(changeset, :date)
      period = get_field(changeset, :repayment_period)
      
      if date && period && !get_field(changeset, :due_date) do
        due_date = Date.add(date, period * 30)
        put_change(changeset, :due_date, due_date)
      else
        changeset
      end
    else
      changeset
    end
  end

  # 元利均等返済の月次返済額計算
  @spec calculate_payment(Decimal.t(), Decimal.t(), integer()) :: Decimal.t()
  defp calculate_payment(principal, annual_rate, months) do
    # 月利に変換
    monthly_rate = 
      annual_rate
      |> Decimal.div(Decimal.new(100))
      |> Decimal.div(Decimal.new(12))
    
    if Decimal.compare(monthly_rate, Decimal.new(0)) == :eq do
      # 利率0%の場合は単純に均等割り
      Decimal.div(principal, Decimal.new(months))
    else
      # 元利均等返済の公式: P * r * (1+r)^n / ((1+r)^n - 1)
      # P: 元金, r: 月利, n: 返済回数
      one = Decimal.new(1)
      rate_plus_one = Decimal.add(one, monthly_rate)
      
      # (1+r)^n を計算
      power = power_decimal(rate_plus_one, months)
      
      # P * r * (1+r)^n
      numerator = 
        principal
        |> Decimal.mult(monthly_rate)
        |> Decimal.mult(power)
      
      # (1+r)^n - 1
      denominator = Decimal.sub(power, one)
      
      # 最終的な月次返済額
      Decimal.div(numerator, denominator)
      |> Decimal.round(2)
    end
  end

  # Decimal のべき乗計算
  @spec power_decimal(Decimal.t(), integer()) :: Decimal.t()
  defp power_decimal(base, exponent) when exponent >= 0 do
    Enum.reduce(1..exponent, Decimal.new(1), fn _, acc ->
      Decimal.mult(acc, base)
    end)
  end
end
