defmodule CashFlowApi.ProjectsTest do
  use CashFlowApi.DataCase
  
  alias CashFlowApi.Projects
  alias CashFlowApi.Projects.Project
  
  # =====================================
  # Fixtures
  # =====================================
  
  def project_fixture(attrs \\ %{}) do
    {:ok, project} =
      attrs
      |> Enum.into(%{
        name: "Test Project",
        client: "Test Client",
        status: :active,
        contract_type: :monthly,
        monthly_revenue: "100000.00",
        expected_duration: 12,
        start_date: ~D[2025-01-01],
        end_date: ~D[2025-12-31],
        description: "Test project description",
        risk_level: :medium,
        probability: 75
      })
      |> Projects.create_project()
    
    project
  end
  
  # =====================================
  # list_projects/1 Tests
  # =====================================
  
  describe "list_projects/1" do
    test "returns empty list when no projects exist" do
      assert {:ok, %{data: [], meta: meta}} = Projects.list_projects()
      assert meta.total_count == 0
    end
    
    test "returns all projects" do
      project1 = project_fixture(%{name: "Project 1"})
      project2 = project_fixture(%{name: "Project 2"})
      
      assert {:ok, %{data: projects, meta: _meta}} = Projects.list_projects()
      assert length(projects) == 2
      project_ids = Enum.map(projects, & &1.id)
      assert project1.id in project_ids
      assert project2.id in project_ids
    end
    
    test "filters by status" do
      _active = project_fixture(%{status: :active})
      _pending = project_fixture(%{status: :pending})
      
      assert {:ok, %{data: projects, meta: _}} = 
        Projects.list_projects(filters: %{"status" => "active"})
      
      assert length(projects) == 1
      assert hd(projects).status == :active
    end
    
    test "filters by multiple statuses" do
      active = project_fixture(%{status: :active})
      pending = project_fixture(%{status: :pending})
      _completed = project_fixture(%{status: :completed})
      
      assert {:ok, %{data: projects, meta: _}} = 
        Projects.list_projects(filters: %{"status" => ["active", "pending"]})
      
      assert length(projects) == 2
      project_ids = Enum.map(projects, & &1.id)
      assert active.id in project_ids
      assert pending.id in project_ids
    end
    
    test "filters by client" do
      _project1 = project_fixture(%{client: "ACME Corp"})
      project2 = project_fixture(%{client: "Beta Inc"})
      
      assert {:ok, %{data: projects, meta: _}} = 
        Projects.list_projects(filters: %{"client" => "Beta"})
      
      assert length(projects) == 1
      assert hd(projects).id == project2.id
    end
    
    test "filters by date range" do
      _old = project_fixture(%{start_date: ~D[2024-01-01]})
      new = project_fixture(%{start_date: ~D[2025-06-01]})
      
      assert {:ok, %{data: projects, meta: _}} = 
        Projects.list_projects(
          filters: %{
            "start_date_from" => "2025-01-01",
            "start_date_to" => "2025-12-31"
          }
        )
      
      assert length(projects) == 1
      assert hd(projects).id == new.id
    end
    
    test "filters by risk level" do
      _low = project_fixture(%{risk_level: :low})
      high = project_fixture(%{risk_level: :high})
      
      assert {:ok, %{data: projects, meta: _}} = 
        Projects.list_projects(filters: %{"risk_level" => "high"})
      
      assert length(projects) == 1
      assert hd(projects).id == high.id
    end
    
    test "filters by probability range" do
      _low = project_fixture(%{probability: 25})
      mid = project_fixture(%{probability: 50})
      _high = project_fixture(%{probability: 95})
      
      assert {:ok, %{data: projects, meta: _}} = 
        Projects.list_projects(
          filters: %{
            "probability_min" => "40",
            "probability_max" => "60"
          }
        )
      
      assert length(projects) == 1
      assert hd(projects).id == mid.id
    end
    
    test "applies search filter" do
      project1 = project_fixture(%{name: "Alpha Project", client: "Company A"})
      _project2 = project_fixture(%{name: "Beta Project", client: "Company B"})
      
      assert {:ok, %{data: projects, meta: _}} = 
        Projects.list_projects(filters: %{"search" => "Alpha"})
      
      assert length(projects) == 1
      assert hd(projects).id == project1.id
    end
    
    test "sorts by field ascending" do
      project2 = project_fixture(%{name: "B Project"})
      project1 = project_fixture(%{name: "A Project"})
      
      assert {:ok, %{data: projects, meta: _}} = 
        Projects.list_projects(sort: ["name"])
      
      assert [first, second] = projects
      assert first.id == project1.id
      assert second.id == project2.id
    end
    
    test "sorts by field descending" do
      project1 = project_fixture(%{name: "A Project"})
      project2 = project_fixture(%{name: "B Project"})
      
      assert {:ok, %{data: projects, meta: _}} = 
        Projects.list_projects(sort: ["-name"])
      
      assert [first, second] = projects
      assert first.id == project2.id
      assert second.id == project1.id
    end
    
    test "applies pagination" do
      for i <- 1..5 do
        project_fixture(%{name: "Project #{i}"})
      end
      
      assert {:ok, %{data: projects, meta: meta}} = 
        Projects.list_projects(page: {1, 2, nil})
      
      assert length(projects) == 2
      assert meta.total_count == 5
      assert meta.page_size == 2
    end
  end
  
  # =====================================
  # get_project/1 Tests
  # =====================================
  
  describe "get_project/1" do
    test "returns project when it exists" do
      project = project_fixture()
      assert {:ok, fetched} = Projects.get_project(project.id)
      assert fetched.id == project.id
    end
    
    test "returns error when project doesn't exist" do
      assert {:error, :not_found} = Projects.get_project(Ecto.UUID.generate())
    end
    
    test "returns error for invalid UUID" do
      assert {:error, :not_found} = Projects.get_project("invalid-id")
    end
  end
  
  # =====================================
  # create_project/1 Tests
  # =====================================
  
  describe "create_project/1" do
    test "creates project with valid data" do
      valid_attrs = %{
        name: "New Project",
        client: "New Client",
        status: :active,
        contract_type: :fixed,
        monthly_revenue: "50000.00",
        expected_duration: 6,
        start_date: ~D[2025-01-01],
        risk_level: :low,
        probability: 90
      }
      
      assert {:ok, project} = Projects.create_project(valid_attrs)
      assert project.name == "New Project"
      assert project.client == "New Client"
      assert project.status == :active
      assert Decimal.equal?(project.monthly_revenue, Decimal.new("50000.00"))
    end
    
    test "returns error changeset with invalid data" do
      assert {:error, changeset} = Projects.create_project(%{})
      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end
    
    test "validates probability range" do
      attrs = %{
        name: "Test",
        start_date: ~D[2025-01-01],
        probability: 150
      }
      
      assert {:error, changeset} = Projects.create_project(attrs)
      assert %{probability: ["is invalid"]} = errors_on(changeset)
    end
    
    test "validates monthly_revenue is non-negative" do
      attrs = %{
        name: "Test",
        start_date: ~D[2025-01-01],
        monthly_revenue: "-1000"
      }
      
      assert {:error, changeset} = Projects.create_project(attrs)
      assert %{monthly_revenue: ["must be greater than or equal to 0"]} = errors_on(changeset)
    end
    
    test "validates end_date is after start_date" do
      attrs = %{
        name: "Test",
        start_date: ~D[2025-06-01],
        end_date: ~D[2025-01-01]
      }
      
      assert {:error, changeset} = Projects.create_project(attrs)
      assert %{end_date: ["must be >= start_date"]} = errors_on(changeset)
    end
  end
  
  # =====================================
  # update_project/2 Tests
  # =====================================
  
  describe "update_project/2" do
    test "updates project with valid data" do
      project = project_fixture()
      update_attrs = %{name: "Updated Name", probability: 85}
      
      assert {:ok, updated} = Projects.update_project(project, update_attrs)
      assert updated.name == "Updated Name"
      assert updated.probability == 85
    end
    
    test "updates project by ID" do
      project = project_fixture()
      update_attrs = %{name: "Updated Name"}
      
      assert {:ok, updated} = Projects.update_project(project.id, update_attrs)
      assert updated.name == "Updated Name"
    end
    
    test "returns error changeset with invalid data" do
      project = project_fixture()
      assert {:error, changeset} = Projects.update_project(project, %{probability: 200})
      assert %{probability: ["is invalid"]} = errors_on(changeset)
    end
    
    test "returns not found for non-existent ID" do
      assert {:error, :not_found} = 
        Projects.update_project(Ecto.UUID.generate(), %{name: "Test"})
    end
  end
  
  # =====================================
  # delete_project/1 Tests
  # =====================================
  
  describe "delete_project/1" do
    test "deletes the project" do
      project = project_fixture()
      assert {:ok, deleted} = Projects.delete_project(project)
      assert deleted.id == project.id
      assert {:error, :not_found} = Projects.get_project(project.id)
    end
    
    test "deletes project by ID" do
      project = project_fixture()
      assert {:ok, _} = Projects.delete_project(project.id)
      assert {:error, :not_found} = Projects.get_project(project.id)
    end
    
    test "returns not found for non-existent ID" do
      assert {:error, :not_found} = Projects.delete_project(Ecto.UUID.generate())
    end
  end
  
  # =====================================
  # Business Logic Tests
  # =====================================
  
  describe "update_project_status/2" do
    test "updates project status" do
      project = project_fixture(%{status: :pending})
      
      assert {:ok, updated} = Projects.update_project_status(project.id, :active)
      assert updated.status == :active
    end
    
    test "validates allowed status values" do
      project = project_fixture()
      
      assert {:error, changeset} = Projects.update_project_status(project.id, :invalid)
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end
  end
  
  describe "calculate_monthly_revenue/1" do
    test "calculates total revenue with risk adjustment" do
      _project1 = project_fixture(%{
        status: :active,
        monthly_revenue: "100000",
        probability: 80,
        risk_level: :low
      })
      
      _project2 = project_fixture(%{
        status: :active,
        monthly_revenue: "50000",
        probability: 60,
        risk_level: :high
      })
      
      _completed = project_fixture(%{
        status: :completed,
        monthly_revenue: "200000"
      })
      
      revenue = Projects.calculate_monthly_revenue(risk_adjusted: true)
      
      # Project 1: 100000 * 0.8 = 80000
      # Project 2: 50000 * 0.6 = 30000
      # Total: 110000
      assert Decimal.equal?(revenue, Decimal.new("110000"))
    end
    
    test "calculates total revenue without risk adjustment" do
      _project1 = project_fixture(%{
        status: :active,
        monthly_revenue: "100000",
        probability: 80
      })
      
      _project2 = project_fixture(%{
        status: :pending,
        monthly_revenue: "50000",
        probability: 60
      })
      
      revenue = Projects.calculate_monthly_revenue(risk_adjusted: false)
      assert Decimal.equal?(revenue, Decimal.new("150000"))
    end
    
    test "excludes completed projects from calculation" do
      _completed = project_fixture(%{
        status: :completed,
        monthly_revenue: "100000"
      })
      
      revenue = Projects.calculate_monthly_revenue()
      assert Decimal.equal?(revenue, Decimal.new("0"))
    end
  end
  
  describe "get_projects_by_risk_level/0" do
    test "groups projects by risk level" do
      _low1 = project_fixture(%{risk_level: :low})
      _low2 = project_fixture(%{risk_level: :low})
      _medium = project_fixture(%{risk_level: :medium})
      _high = project_fixture(%{risk_level: :high})
      
      stats = Projects.get_projects_by_risk_level()
      
      assert stats[:low] == 2
      assert stats[:medium] == 1
      assert stats[:high] == 1
    end
  end
  
  describe "get_project_statistics/0" do
    test "returns comprehensive statistics" do
      project_fixture(%{status: :active, risk_level: :low, monthly_revenue: "100000", probability: 80})
      project_fixture(%{status: :pending, risk_level: :medium, monthly_revenue: "50000", probability: 60})
      project_fixture(%{status: :completed, risk_level: :high})
      
      stats = Projects.get_project_statistics()
      
      assert stats.total_projects == 3
      assert stats.active_projects == 1
      assert Decimal.equal?(stats.total_monthly_revenue, Decimal.new("150000"))
      assert Decimal.equal?(stats.risk_adjusted_revenue, Decimal.new("110000"))
      assert stats.by_risk_level[:low] == 1
      assert stats.by_risk_level[:medium] == 1
      assert stats.by_risk_level[:high] == 1
      assert stats.by_status[:active] == 1
      assert stats.by_status[:pending] == 1
      assert stats.by_status[:completed] == 1
    end
  end
end
