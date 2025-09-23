defmodule CashFlowApi.Projects.ProjectTest do
  use CashFlowApi.DataCase, async: true
  
  alias CashFlowApi.Projects.Project
  
  describe "changeset/2" do
    @valid_attrs %{
      name: "Test Project",
      client: "Test Client",
      status: :active,
      contract_type: :monthly,
      monthly_revenue: "100000.00",
      expected_duration: 6,
      start_date: ~D[2025-01-01],
      end_date: ~D[2025-06-30],
      description: "Test description",
      risk_level: :medium,
      probability: 80
    }
    
    test "valid changeset with all attributes" do
      changeset = Project.changeset(%Project{}, @valid_attrs)
      assert changeset.valid?
    end
    
    test "valid changeset with only required fields" do
      attrs = %{
        name: "Minimal Project",
        start_date: ~D[2025-01-01]
      }
      changeset = Project.changeset(%Project{}, attrs)
      assert changeset.valid?
    end
    
    test "invalid without name" do
      attrs = Map.delete(@valid_attrs, :name)
      changeset = Project.changeset(%Project{}, attrs)
      refute changeset.valid?
      assert errors_on(changeset).name == ["can't be blank"]
    end
    
    test "invalid without start_date" do
      attrs = Map.delete(@valid_attrs, :start_date)
      changeset = Project.changeset(%Project{}, attrs)
      refute changeset.valid?
      assert errors_on(changeset).start_date == ["can't be blank"]
    end
    
    test "invalid with negative monthly_revenue" do
      attrs = Map.put(@valid_attrs, :monthly_revenue, "-1000.00")
      changeset = Project.changeset(%Project{}, attrs)
      refute changeset.valid?
      assert errors_on(changeset).monthly_revenue == ["must be greater than or equal to 0"]
    end
    
    test "invalid with negative expected_duration" do
      attrs = Map.put(@valid_attrs, :expected_duration, -1)
      changeset = Project.changeset(%Project{}, attrs)
      refute changeset.valid?
      assert errors_on(changeset).expected_duration == ["must be greater than or equal to 0"]
    end
    
    test "invalid with probability less than 0" do
      attrs = Map.put(@valid_attrs, :probability, -10)
      changeset = Project.changeset(%Project{}, attrs)
      refute changeset.valid?
      assert errors_on(changeset).probability
    end
    
    test "invalid with probability greater than 100" do
      attrs = Map.put(@valid_attrs, :probability, 150)
      changeset = Project.changeset(%Project{}, attrs)
      refute changeset.valid?
      assert errors_on(changeset).probability
    end
    
    test "invalid when end_date is before start_date" do
      attrs = Map.merge(@valid_attrs, %{
        start_date: ~D[2025-06-01],
        end_date: ~D[2025-01-01]
      })
      changeset = Project.changeset(%Project{}, attrs)
      refute changeset.valid?
      assert errors_on(changeset).end_date == ["must be equal to or after start_date"]
    end
    
    test "valid when end_date equals start_date" do
      attrs = Map.merge(@valid_attrs, %{
        start_date: ~D[2025-01-01],
        end_date: ~D[2025-01-01]
      })
      changeset = Project.changeset(%Project{}, attrs)
      assert changeset.valid?
    end
    
    test "name length validation" do
      attrs = Map.put(@valid_attrs, :name, "")
      changeset = Project.changeset(%Project{}, attrs)
      refute changeset.valid?
      
      # Test max length (255 characters)
      long_name = String.duplicate("a", 256)
      attrs = Map.put(@valid_attrs, :name, long_name)
      changeset = Project.changeset(%Project{}, attrs)
      refute changeset.valid?
    end
    
    test "default values" do
      changeset = Project.changeset(%Project{}, %{
        name: "Test",
        start_date: ~D[2025-01-01]
      })
      
      project = Ecto.Changeset.apply_changes(changeset)
      assert project.status == :pending
      assert project.risk_level == :medium
      assert project.probability == 100
      assert Decimal.equal?(project.monthly_revenue, Decimal.new(0))
    end
  end
  
  describe "status_changeset/2" do
    test "valid status transition from pending to active" do
      project = %Project{status: :pending}
      changeset = Project.status_changeset(project, %{status: :active})
      assert changeset.valid?
    end
    
    test "valid status transition from active to completed" do
      project = %Project{status: :active}
      changeset = Project.status_changeset(project, %{status: :completed})
      assert changeset.valid?
    end
    
    test "invalid status transition from completed to active" do
      project = %Project{status: :completed}
      changeset = Project.status_changeset(project, %{status: :active})
      refute changeset.valid?
      assert errors_on(changeset).status
    end
    
    test "invalid status transition from paused to pending" do
      project = %Project{status: :paused}
      changeset = Project.status_changeset(project, %{status: :pending})
      refute changeset.valid?
      assert errors_on(changeset).status
    end
  end
  
  describe "risk_adjusted_revenue/1" do
    test "calculates correctly with 100% probability" do
      project = %Project{
        monthly_revenue: Decimal.new("100000.00"),
        probability: 100
      }
      result = Project.risk_adjusted_revenue(project)
      assert Decimal.equal?(result, Decimal.new("100000.00"))
    end
    
    test "calculates correctly with 80% probability" do
      project = %Project{
        monthly_revenue: Decimal.new("100000.00"),
        probability: 80
      }
      result = Project.risk_adjusted_revenue(project)
      assert Decimal.equal?(result, Decimal.new("80000.00"))
    end
    
    test "calculates correctly with 0% probability" do
      project = %Project{
        monthly_revenue: Decimal.new("100000.00"),
        probability: 0
      }
      result = Project.risk_adjusted_revenue(project)
      assert Decimal.equal?(result, Decimal.new("0.00"))
    end
  end
  
  describe "total_expected_revenue/1" do
    test "calculates correctly with duration" do
      project = %Project{
        monthly_revenue: Decimal.new("100000.00"),
        expected_duration: 6
      }
      result = Project.total_expected_revenue(project)
      assert Decimal.equal?(result, Decimal.new("600000.00"))
    end
    
    test "returns nil when duration is nil" do
      project = %Project{
        monthly_revenue: Decimal.new("100000.00"),
        expected_duration: nil
      }
      result = Project.total_expected_revenue(project)
      assert is_nil(result)
    end
  end
  
  describe "query helpers" do
    setup do
      projects = [
        %Project{name: "Active Project", status: :active, updated_at: ~N[2025-01-02 10:00:00]},
        %Project{name: "Pending Project", status: :pending, updated_at: ~N[2025-01-03 10:00:00]},
        %Project{name: "Completed Project", status: :completed, updated_at: ~N[2025-01-01 10:00:00]},
        %Project{name: "Paused Project", status: :paused, updated_at: ~N[2025-01-04 10:00:00]}
      ]
      
      Enum.each(projects, &Repo.insert!/1)
      :ok
    end
    
    test "active/1 filters active and pending projects" do
      query = Project |> Project.active()
      results = Repo.all(query)
      
      assert length(results) == 2
      assert Enum.all?(results, &(&1.status in [:active, :pending]))
    end
    
    test "recent/1 orders by updated_at descending" do
      query = Project |> Project.recent()
      results = Repo.all(query)
      
      names = Enum.map(results, & &1.name)
      assert names == ["Paused Project", "Pending Project", "Active Project", "Completed Project"]
    end
  end
end
