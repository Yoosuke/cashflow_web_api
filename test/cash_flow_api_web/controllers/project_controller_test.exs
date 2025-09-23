defmodule CashFlowApiWeb.ProjectControllerTest do
  @moduledoc """
  ProjectControllerのテスト。
  
  CRUD操作、認可、フィルタリング、ソート、ページネーション、
  エラーハンドリングをカバー。
  """
  use CashFlowApiWeb.ConnCase, async: true
  
  alias CashFlowApi.Projects
  alias CashFlowApi.Projects.Project
  alias CashFlowApi.Auth.Token
  
  # テスト用のトークン生成
  @admin_token Token.generate_access_token(%{"sub" => "admin-123", "role" => "admin"})
  @analyst_token Token.generate_access_token(%{"sub" => "analyst-123", "role" => "analyst"})
  @viewer_token Token.generate_access_token(%{"sub" => "viewer-123", "role" => "viewer"})
  
  # テストデータ
  @valid_attrs %{
    "name" => "Test Project",
    "client" => "Test Client",
    "status" => "active",
    "contract_type" => "monthly",
    "monthly_revenue" => "120000",
    "expected_duration" => 6,
    "start_date" => "2025-10-01",
    "risk_level" => "medium",
    "probability" => 80,
    "description" => "Test project description"
  }
  
  @update_attrs %{
    "name" => "Updated Project",
    "status" => "completed",
    "monthly_revenue" => "150000",
    "probability" => 90
  }
  
  @invalid_attrs %{
    "name" => nil,
    "start_date" => nil,
    "probability" => 150
  }
  
  # ヘルパー関数
  defp create_project(attrs \\ %{}) do
    attrs = Map.merge(@valid_attrs, attrs)
    {:ok, project} = Projects.create_project(attrs)
    project
  end
  
  defp auth_header(token) do
    [{"authorization", "Bearer #{token}"}]
  end
  
  describe "index" do
    test "lists all projects with viewer role", %{conn: conn} do
      project1 = create_project(%{"name" => "Project 1"})
      project2 = create_project(%{"name" => "Project 2"})
      
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> get(~p"/api/v1/projects")
      
      assert json_response(conn, 200)
      response = json_response(conn, 200)
      
      assert %{"data" => projects, "meta" => meta} = response
      assert length(projects) >= 2
      assert %{"has_more" => false} = meta
      
      # プロジェクトデータ検証
      project_names = Enum.map(projects, & &1["attributes"]["name"])
      assert "Project 1" in project_names
      assert "Project 2" in project_names
    end
    
    test "applies status filter", %{conn: conn} do
      _active = create_project(%{"status" => "active", "name" => "Active"})
      _pending = create_project(%{"status" => "pending", "name" => "Pending"})
      
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> get(~p"/api/v1/projects", %{"filter[status]" => "active"})
      
      response = json_response(conn, 200)
      projects = response["data"]
      
      assert Enum.all?(projects, & &1["attributes"]["status"] == "active")
    end
    
    test "applies client filter", %{conn: conn} do
      create_project(%{"client" => "Acme Corp"})
      create_project(%{"client" => "Beta Inc"})
      
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> get(~p"/api/v1/projects", %{"filter[client]" => "Acme"})
      
      response = json_response(conn, 200)
      projects = response["data"]
      
      assert Enum.all?(projects, fn p ->
        String.contains?(p["attributes"]["client"], "Acme")
      end)
    end
    
    test "applies date range filter", %{conn: conn} do
      create_project(%{"start_date" => "2025-01-01"})
      create_project(%{"start_date" => "2025-06-01"})
      create_project(%{"start_date" => "2025-12-01"})
      
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> get(~p"/api/v1/projects", %{
          "filter[start_date_from]" => "2025-05-01",
          "filter[start_date_to]" => "2025-11-30"
        })
      
      response = json_response(conn, 200)
      projects = response["data"]
      
      # 2025-06-01のプロジェクトのみ該当
      assert length(projects) >= 1
      assert Enum.any?(projects, & &1["attributes"]["start_date"] == "2025-06-01")
    end
    
    test "applies sorting", %{conn: conn} do
      create_project(%{"name" => "A Project", "monthly_revenue" => "100000"})
      create_project(%{"name" => "B Project", "monthly_revenue" => "200000"})
      create_project(%{"name" => "C Project", "monthly_revenue" => "150000"})
      
      # 名前で昇順ソート
      conn1 = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> get(~p"/api/v1/projects", %{"sort" => "name"})
      
      projects1 = json_response(conn1, 200)["data"]
      names1 = Enum.map(projects1, & &1["attributes"]["name"])
      assert names1 == Enum.sort(names1)
      
      # 収益で降順ソート
      conn2 = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> get(~p"/api/v1/projects", %{"sort" => "-monthly_revenue"})
      
      projects2 = json_response(conn2, 200)["data"]
      revenues = Enum.map(projects2, & &1["attributes"]["monthly_revenue"])
      assert revenues == Enum.sort(revenues, :desc)
    end
    
    test "applies pagination", %{conn: conn} do
      # 5つのプロジェクトを作成
      for i <- 1..5 do
        create_project(%{"name" => "Project #{i}"})
      end
      
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> get(~p"/api/v1/projects", %{"page_size" => "2"})
      
      response = json_response(conn, 200)
      assert length(response["data"]) <= 2
      assert response["meta"]["has_more"] == true
      assert response["meta"]["next_cursor"] != nil
    end
    
    test "requires authentication", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/projects")
      assert json_response(conn, 401)["errors"]
    end
  end
  
  describe "show" do
    setup do
      project = create_project()
      {:ok, project: project}
    end
    
    test "returns project with valid id", %{conn: conn, project: project} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> get(~p"/api/v1/projects/#{project.id}")
      
      response = json_response(conn, 200)
      assert response["data"]["id"] == project.id
      assert response["data"]["attributes"]["name"] == project.name
    end
    
    test "returns 404 for non-existent project", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> get(~p"/api/v1/projects/#{fake_id}")
      
      assert json_response(conn, 404)["errors"]
    end
    
    test "requires authentication", %{conn: conn, project: project} do
      conn = get(conn, ~p"/api/v1/projects/#{project.id}")
      assert json_response(conn, 401)["errors"]
    end
  end
  
  describe "create" do
    test "creates project with analyst role", %{conn: conn} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@analyst_token}")
        |> post(~p"/api/v1/projects", @valid_attrs)
      
      assert %{"id" => id} = json_response(conn, 201)["data"]
      assert response_header(conn, "location") =~ "/api/v1/projects/#{id}"
      
      # 作成されたプロジェクトを確認
      {:ok, project} = Projects.get_project(id)
      assert project.name == @valid_attrs["name"]
      assert project.client == @valid_attrs["client"]
    end
    
    test "creates project with admin role", %{conn: conn} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@admin_token}")
        |> post(~p"/api/v1/projects", @valid_attrs)
      
      assert json_response(conn, 201)["data"]["id"]
    end
    
    test "fails with viewer role", %{conn: conn} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> post(~p"/api/v1/projects", @valid_attrs)
      
      assert json_response(conn, 403)["errors"]
    end
    
    test "returns validation errors for invalid data", %{conn: conn} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@analyst_token}")
        |> post(~p"/api/v1/projects", @invalid_attrs)
      
      errors = json_response(conn, 422)["errors"]
      assert is_list(errors)
      assert Enum.any?(errors, & &1["code"] == "validation_error")
    end
  end
  
  describe "update" do
    setup do
      project = create_project()
      {:ok, project: project}
    end
    
    test "updates project with admin role", %{conn: conn, project: project} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@admin_token}")
        |> put(~p"/api/v1/projects/#{project.id}", @update_attrs)
      
      response = json_response(conn, 200)["data"]
      assert response["attributes"]["name"] == "Updated Project"
      assert response["attributes"]["status"] == "completed"
    end
    
    test "fails with analyst role", %{conn: conn, project: project} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@analyst_token}")
        |> put(~p"/api/v1/projects/#{project.id}", @update_attrs)
      
      assert json_response(conn, 403)["errors"]
    end
    
    test "fails with viewer role", %{conn: conn, project: project} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> put(~p"/api/v1/projects/#{project.id}", @update_attrs)
      
      assert json_response(conn, 403)["errors"]
    end
    
    test "returns 404 for non-existent project", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@admin_token}")
        |> put(~p"/api/v1/projects/#{fake_id}", @update_attrs)
      
      assert json_response(conn, 404)["errors"]
    end
  end
  
  describe "delete" do
    setup do
      project = create_project()
      {:ok, project: project}
    end
    
    test "deletes project with admin role", %{conn: conn, project: project} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@admin_token}")
        |> delete(~p"/api/v1/projects/#{project.id}")
      
      assert response(conn, 204)
      assert {:error, :not_found} = Projects.get_project(project.id)
    end
    
    test "fails with analyst role", %{conn: conn, project: project} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@analyst_token}")
        |> delete(~p"/api/v1/projects/#{project.id}")
      
      assert json_response(conn, 403)["errors"]
    end
    
    test "fails with viewer role", %{conn: conn, project: project} do
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@viewer_token}")
        |> delete(~p"/api/v1/projects/#{project.id}")
      
      assert json_response(conn, 403)["errors"]
    end
    
    test "returns 404 for non-existent project", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{@admin_token}")
        |> delete(~p"/api/v1/projects/#{fake_id}")
      
      assert json_response(conn, 404)["errors"]
    end
  end
end
