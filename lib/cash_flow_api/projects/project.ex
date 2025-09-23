defmodule CashFlowApi.Projects.Project do
  @moduledoc """
  Project schema for managing project information and revenue tracking.
  
  Projects are the core revenue-generating entities in the cash flow system,
  representing client engagements with various contract types and risk profiles.
  """
  
  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query
  
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  
  @type t :: %__MODULE__{
    id: binary() | nil,
    name: String.t(),
    client: String.t() | nil,
    status: atom(),
    contract_type: atom() | nil,
    monthly_revenue: Decimal.t(),
    expected_duration: integer() | nil,
    start_date: Date.t(),
    end_date: Date.t() | nil,
    description: String.t() | nil,
    risk_level: atom(),
    probability: integer(),
    inserted_at: DateTime.t() | nil,
    updated_at: DateTime.t() | nil
  }
  
  @project_statuses [:active, :pending, :completed, :paused]
  @contract_types [:fixed, :monthly, :hourly, :commission]
  @risk_levels [:low, :medium, :high]
  
  @doc """
  Project status values
  """
  def statuses, do: @project_statuses
  
  @doc """
  Contract type values
  """
  def contract_types, do: @contract_types
  
  @doc """
  Risk level values
  """
  def risk_levels, do: @risk_levels
  
  schema "projects" do
    field :name, :string
    field :client, :string
    field :status, Ecto.Enum, values: @project_statuses, default: :pending
    field :contract_type, Ecto.Enum, values: @contract_types
    field :monthly_revenue, :decimal, default: Decimal.new(0)
    field :expected_duration, :integer
    field :start_date, :date
    field :end_date, :date
    field :description, :string
    field :risk_level, Ecto.Enum, values: @risk_levels, default: :medium
    field :probability, :integer, default: 100
    
    timestamps()
  end
  
  @required_fields [:name, :start_date]
  @optional_fields [:client, :status, :contract_type, :monthly_revenue, 
                    :expected_duration, :end_date, :description, :risk_level, :probability]
  
  @doc """
  Creates a changeset for a project with validation.
  
  ## Examples
  
      iex> changeset(%Project{}, %{name: "New Project", start_date: ~D[2025-01-01]})
      %Ecto.Changeset{valid?: true}
      
      iex> changeset(%Project{}, %{name: "Project", probability: 150})
      %Ecto.Changeset{valid?: false}
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(project, attrs) do
    project
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:client, max: 255)
    |> validate_number(:monthly_revenue, greater_than_or_equal_to: 0)
    |> validate_number(:expected_duration, greater_than_or_equal_to: 0)
    |> validate_number(:probability, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_date_range()
  end
  
  @doc """
  Creates a changeset for updating project status.
  
  ## Examples
  
      iex> status_changeset(project, %{status: :active})
      %Ecto.Changeset{valid?: true}
  """
  @spec status_changeset(t(), map()) :: Ecto.Changeset.t()
  def status_changeset(project, attrs) do
    project
    |> cast(attrs, [:status])
    |> validate_required([:status])
    |> validate_status_transition()
  end
  
  # Private functions
  
  @spec validate_date_range(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_date_range(changeset) do
    start_date = get_field(changeset, :start_date)
    end_date = get_field(changeset, :end_date)
    
    if start_date && end_date && Date.compare(end_date, start_date) == :lt do
      add_error(changeset, :end_date, "must be equal to or after start_date")
    else
      changeset
    end
  end
  
  @spec validate_status_transition(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_status_transition(changeset) do
    current_status = changeset.data.status
    new_status = get_field(changeset, :status)
    
    valid_transition? = case {current_status, new_status} do
      # Cannot reactivate a completed project
      {:completed, :active} -> false
      {:completed, :pending} -> false
      # Paused projects can only be resumed to active or completed
      {:paused, :pending} -> false
      # Any other transition is valid
      _ -> true
    end
    
    if valid_transition? do
      changeset
    else
      add_error(changeset, :status, "invalid status transition from #{current_status} to #{new_status}")
    end
  end
  
  @doc """
  Filters projects by active status (not completed or paused).
  """
  @spec active(Ecto.Queryable.t()) :: Ecto.Query.t()
  def active(query) do
    from p in query, where: p.status in [:active, :pending]
  end
  
  @doc """
  Orders projects by most recently updated.
  """
  @spec recent(Ecto.Queryable.t()) :: Ecto.Query.t()
  def recent(query) do
    from p in query, order_by: [desc: p.updated_at]
  end
  
  @doc """
  Calculates the risk-adjusted revenue for a project.
  
  ## Examples
  
      iex> risk_adjusted_revenue(%Project{monthly_revenue: Decimal.new("100000"), probability: 80})
      #Decimal<80000.00>
  """
  @spec risk_adjusted_revenue(t()) :: Decimal.t()
  def risk_adjusted_revenue(%__MODULE__{monthly_revenue: revenue, probability: prob}) do
    revenue
    |> Decimal.mult(Decimal.new(prob))
    |> Decimal.div(Decimal.new(100))
    |> Decimal.round(2)
  end
  
  @doc """
  Calculates the total expected revenue for the project duration.
  
  ## Examples
  
      iex> total_expected_revenue(%Project{monthly_revenue: Decimal.new("100000"), expected_duration: 6})
      #Decimal<600000.00>
  """
  @spec total_expected_revenue(t()) :: Decimal.t() | nil
  def total_expected_revenue(%__MODULE__{monthly_revenue: _revenue, expected_duration: nil}), do: nil
  def total_expected_revenue(%__MODULE__{monthly_revenue: revenue, expected_duration: duration}) do
    Decimal.mult(revenue, Decimal.new(duration))
  end
end
