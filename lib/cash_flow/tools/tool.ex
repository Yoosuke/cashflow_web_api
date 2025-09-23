defmodule CashFlow.Tools.Tool do
  @moduledoc """
  Tool スキーマ：ビジネスツールの管理
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime]

  @statuses [:active, :trial, :cancelled]
  @required_fields [:name, :monthly_cost]
  @optional_fields [:category, :time_saved, :revenue_contribution, :description, 
                    :status, :vendor, :contract_end_date, :notes]
  
  @type t :: %__MODULE__{
    id: binary() | nil,
    name: String.t(),
    category: String.t() | nil,
    monthly_cost: Decimal.t(),
    time_saved: integer(),
    revenue_contribution: Decimal.t(),
    description: String.t() | nil,
    status: atom(),
    vendor: String.t() | nil,
    contract_end_date: Date.t() | nil,
    notes: String.t() | nil,
    inserted_at: DateTime.t() | nil,
    updated_at: DateTime.t() | nil
  }

  schema "tools" do
    field :name, :string
    field :category, :string
    field :monthly_cost, :decimal, default: 0
    field :time_saved, :integer, default: 0  # hours per month
    field :revenue_contribution, :decimal, default: 0
    field :description, :string
    field :status, Ecto.Enum, values: @statuses, default: :active
    field :vendor, :string
    field :contract_end_date, :date
    field :notes, :string
    
    timestamps()
  end

  @doc """
  ツール作成・更新用のchangeset
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(tool, attrs) do
    tool
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:name, min: 1, max: 255)
    |> validate_number(:monthly_cost, greater_than_or_equal_to: 0)
    |> validate_number(:time_saved, greater_than_or_equal_to: 0)
    |> validate_number(:revenue_contribution, greater_than_or_equal_to: 0)
    |> validate_status_consistency()
  end

  # ステータスがcancelledの場合のバリデーション
  defp validate_status_consistency(changeset) do
    case get_change(changeset, :status) do
      :cancelled ->
        # cancelledの場合、月額コストが0であることを推奨（警告のみ）
        monthly_cost = get_field(changeset, :monthly_cost)
        if Decimal.gt?(monthly_cost || 0, 0) do
          add_error(changeset, :monthly_cost, 
                   "should be 0 when status is cancelled",
                   validation: :status_consistency,
                   type: :warning)
        else
          changeset
        end
      _ ->
        changeset
    end
  end
end
