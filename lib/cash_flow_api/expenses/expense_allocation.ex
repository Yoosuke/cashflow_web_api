defmodule CashFlowApi.Expenses.ExpenseAllocation do
  @moduledoc """
  経費配賦を表すスキーマ。
  
  経費を複数のプロジェクトに比率で配分するための中間テーブル。
  """

  use Ecto.Schema
  import Ecto.Changeset
  alias Decimal

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          expense_id: Ecto.UUID.t(),
          project_id: Ecto.UUID.t(),
          ratio: Decimal.t(),
          notes: String.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "expense_allocations" do
    field :ratio, :decimal
    field :notes, :string
    
    belongs_to :expense, CashFlowApi.Expenses.Expense
    belongs_to :project, CashFlowApi.Projects.Project
    
    timestamps()
  end

  @required_fields ~w(expense_id project_id ratio)a
  @optional_fields ~w(notes)a

  @doc """
  ExpenseAllocation changeset を生成する。

  ## Examples

      iex> changeset(%ExpenseAllocation{}, %{
      ...>   expense_id: "123e4567-e89b-12d3-a456-426614174000",
      ...>   project_id: "234e5678-e89b-12d3-a456-426614174001",
      ...>   ratio: "60.0"
      ...> })
      #Ecto.Changeset<...>

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(allocation, attrs) do
    allocation
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:ratio, greater_than: 0, less_than_or_equal_to: 100)
    |> foreign_key_constraint(:expense_id)
    |> foreign_key_constraint(:project_id)
    |> unique_constraint([:expense_id, :project_id],
        name: :expense_allocations_expense_id_project_id_index,
        message: "has already been allocated to this project")
  end

  @doc """
  配賦額を計算する。
  
  経費の金額に配賦比率を掛けて、このプロジェクトへの配賦額を計算する。

  ## Examples

      iex> calculate_allocated_amount(
      ...>   %ExpenseAllocation{ratio: Decimal.new("60")},
      ...>   Decimal.new("100000")
      ...> )
      #Decimal<60000>

  """
  @spec calculate_allocated_amount(t(), Decimal.t()) :: Decimal.t()
  def calculate_allocated_amount(%__MODULE__{ratio: ratio}, total_amount) do
    total_amount
    |> Decimal.mult(ratio)
    |> Decimal.div(Decimal.new(100))
    |> Decimal.round(2)
  end
end
