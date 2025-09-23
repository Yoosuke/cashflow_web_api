defmodule CashFlowApiWeb.ExpenseControllerTest do
  use CashFlowApiWeb.ConnCase

  alias CashFlowApi.Expenses.Expenses
  alias CashFlowApi.Projects.Projects
  alias CashFlowApi.Auth.Token

  @create_attrs %{
    name: "AWS利用料",
    category: "variable",
    amount: "50000",
    frequency: "monthly",
    vendor: "Amazon Web Services",
    is_reducible: true,
    reduction_potential: 20,
    priority: "medium",
    is_essential: false,
    description: "クラウドインフラ費用"
  }

  @update_attrs %{
    amount: "60000",
    reduction_potential: 30,
    priority: "high"
  }

  @invalid_attrs %{
    name: nil,
    category: nil,
    amount: nil,
    frequency: nil
  }

  setup %{conn: conn} do
    # テスト用のJWTトークンを生成
    {:ok, token} = Token.generate(%{
      sub: "test-user-id",
      role: "admin",
      exp: DateTime.utc_now() |> DateTime.add(3600, :second) |> DateTime.to_unix()
    })

    conn = 
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("authorization", "Bearer #{token}")

    {:ok, conn: conn}
  end

  describe "index" do
    test "lists all expenses", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/expenses")
      
      assert json_response(conn, 200)["data"] == []
      assert json_response(conn, 200)["meta"]["total"] == 0
    end

    test "lists expenses with filters", %{conn: conn} do
      # テストデータを作成
      {:ok, fixed} = Expenses.create_expense(
        Map.merge(@create_attrs, %{category: "fixed", vendor: "Office Corp"})
      )
      {:ok, _variable} = Expenses.create_expense(
        Map.merge(@create_attrs, %{category: "variable", vendor: "AWS"})
      )

      # categoryフィルタでfixedのみ取得
      conn = get(conn, ~p"/api/v1/expenses?filter[category]=fixed")
      
      assert [expense] = json_response(conn, 200)["data"]
      assert expense["id"] == fixed.id
      assert expense["attributes"]["category"] == "fixed"
    end

    test "lists expenses with sorting", %{conn: conn} do
      {:ok, expense1} = Expenses.create_expense(
        Map.merge(@create_attrs, %{amount: "30000", name: "B Expense"})
      )
      {:ok, expense2} = Expenses.create_expense(
        Map.merge(@create_attrs, %{amount: "60000", name: "A Expense"})
      )

      # 金額の降順でソート
      conn = get(conn, ~p"/api/v1/expenses?sort=-amount")
      
      response = json_response(conn, 200)["data"]
      assert [first, second] = response
      assert first["id"] == expense2.id
      assert second["id"] == expense1.id
    end

    test "filters expenses by vendor", %{conn: conn} do
      {:ok, aws} = Expenses.create_expense(@create_attrs)
      {:ok, _gcp} = Expenses.create_expense(
        Map.merge(@create_attrs, %{vendor: "Google Cloud Platform"})
      )

      conn = get(conn, ~p"/api/v1/expenses?filter[vendor]=Amazon")
      
      assert [expense] = json_response(conn, 200)["data"]
      assert expense["id"] == aws.id
    end

    test "filters expenses by is_reducible", %{conn: conn} do
      {:ok, reducible} = Expenses.create_expense(
        Map.merge(@create_attrs, %{is_reducible: true, reduction_potential: 20})
      )
      {:ok, _non_reducible} = Expenses.create_expense(
        Map.merge(@create_attrs, %{is_reducible: false})
      )

      conn = get(conn, ~p"/api/v1/expenses?filter[is_reducible]=true")
      
      assert [expense] = json_response(conn, 200)["data"]
      assert expense["id"] == reducible.id
      assert expense["attributes"]["is_reducible"] == true
    end

    test "requires authentication", %{conn: conn} do
      conn = 
        conn
        |> delete_req_header("authorization")
        |> get(~p"/api/v1/expenses")
      
      assert json_response(conn, 401)["errors"]
    end
  end

  describe "show" do
    test "shows a specific expense", %{conn: conn} do
      {:ok, expense} = Expenses.create_expense(@create_attrs)
      
      conn = get(conn, ~p"/api/v1/expenses/#{expense.id}")
      
      response = json_response(conn, 200)["data"]
      assert response["id"] == expense.id
      assert response["attributes"]["name"] == "AWS利用料"
      assert response["attributes"]["amount"] == "50000"
      assert response["attributes"]["monthly_amount"] == "50000"
      assert response["attributes"]["yearly_amount"] == "600000"
    end

    test "returns 404 for non-existent expense", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/expenses/#{Ecto.UUID.generate()}")
      
      assert json_response(conn, 404)["errors"]
    end
  end

  describe "create" do
    test "creates expense with valid data", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/expenses", expense: @create_attrs)
      
      assert %{"id" => id} = json_response(conn, 201)["data"]
      assert response = json_response(conn, 201)["data"]
      
      assert response["type"] == "expenses"
      assert response["attributes"]["name"] == "AWS利用料"
      assert response["attributes"]["category"] == "variable"
      assert response["attributes"]["amount"] == "50000"
      assert response["attributes"]["is_reducible"] == true
      assert response["attributes"]["reduction_potential"] == 20
      
      # Locationヘッダーが設定されていることを確認
      assert [location] = get_resp_header(conn, "location")
      assert location == "/api/v1/expenses/#{id}"
    end

    test "returns error for invalid data", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/expenses", expense: @invalid_attrs)
      
      assert json_response(conn, 422)["errors"]
    end

    test "validates reduction potential when reducible", %{conn: conn} do
      attrs = Map.merge(@create_attrs, %{is_reducible: true, reduction_potential: 0})
      
      conn = post(conn, ~p"/api/v1/expenses", expense: attrs)
      
      errors = json_response(conn, 422)["errors"]
      assert Enum.any?(errors, &(&1["field"] == "reduction_potential"))
    end

    test "requires admin role", %{conn: conn} do
      # viewer roleのトークンを生成
      {:ok, token} = Token.generate(%{
        sub: "viewer-id",
        role: "viewer",
        exp: DateTime.utc_now() |> DateTime.add(3600, :second) |> DateTime.to_unix()
      })
      
      conn = 
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post(~p"/api/v1/expenses", expense: @create_attrs)
      
      assert json_response(conn, 403)["errors"]
    end
  end

  describe "update" do
    test "updates expense with valid data", %{conn: conn} do
      {:ok, expense} = Expenses.create_expense(@create_attrs)
      
      conn = put(conn, ~p"/api/v1/expenses/#{expense.id}", expense: @update_attrs)
      
      response = json_response(conn, 200)["data"]
      assert response["id"] == expense.id
      assert response["attributes"]["amount"] == "60000"
      assert response["attributes"]["reduction_potential"] == 30
      assert response["attributes"]["priority"] == "high"
    end

    test "returns error for invalid data", %{conn: conn} do
      {:ok, expense} = Expenses.create_expense(@create_attrs)
      
      conn = put(conn, ~p"/api/v1/expenses/#{expense.id}", expense: @invalid_attrs)
      
      assert json_response(conn, 422)["errors"]
    end

    test "returns 404 for non-existent expense", %{conn: conn} do
      conn = put(
        conn,
        ~p"/api/v1/expenses/#{Ecto.UUID.generate()}",
        expense: @update_attrs
      )
      
      assert json_response(conn, 404)["errors"]
    end
  end

  describe "delete" do
    test "deletes expense", %{conn: conn} do
      {:ok, expense} = Expenses.create_expense(@create_attrs)
      
      conn = delete(conn, ~p"/api/v1/expenses/#{expense.id}")
      
      assert response(conn, 204)
      
      # 削除されたことを確認
      conn = get(conn, ~p"/api/v1/expenses/#{expense.id}")
      assert json_response(conn, 404)["errors"]
    end

    test "returns 404 for non-existent expense", %{conn: conn} do
      conn = delete(conn, ~p"/api/v1/expenses/#{Ecto.UUID.generate()}")
      
      assert json_response(conn, 404)["errors"]
    end
  end

  describe "allocations" do
    test "creates allocations for expense", %{conn: conn} do
      {:ok, expense} = Expenses.create_expense(@create_attrs)
      {:ok, project1} = Projects.create_project(%{
        name: "Project 1",
        status: "active",
        contract_type: "fixed",
        monthly_revenue: "100000",
        start_date: Date.utc_today()
      })
      {:ok, project2} = Projects.create_project(%{
        name: "Project 2",
        status: "active",
        contract_type: "fixed",
        monthly_revenue: "200000",
        start_date: Date.utc_today()
      })
      
      allocations = [
        %{project_id: project1.id, ratio: "60", notes: "Main project"},
        %{project_id: project2.id, ratio: "40", notes: "Sub project"}
      ]
      
      conn = post(
        conn,
        ~p"/api/v1/expenses/#{expense.id}/allocations",
        allocations: allocations
      )
      
      response = json_response(conn, 200)["data"]
      assert length(response) == 2
      
      [alloc1, alloc2] = response
      assert alloc1["attributes"]["ratio"] == "60"
      assert alloc2["attributes"]["ratio"] == "40"
    end

    test "returns error when total ratio exceeds 100", %{conn: conn} do
      {:ok, expense} = Expenses.create_expense(@create_attrs)
      {:ok, project1} = create_project()
      {:ok, project2} = create_project()
      
      allocations = [
        %{project_id: project1.id, ratio: "60"},
        %{project_id: project2.id, ratio: "50"} # Total: 110%
      ]
      
      conn = post(
        conn,
        ~p"/api/v1/expenses/#{expense.id}/allocations",
        allocations: allocations
      )
      
      assert json_response(conn, 422)["errors"]
    end

    test "gets allocations for expense", %{conn: conn} do
      {:ok, expense} = Expenses.create_expense(@create_attrs)
      {:ok, project} = create_project()
      
      Expenses.create_allocations(expense, [
        %{project_id: project.id, ratio: "100", notes: "Full allocation"}
      ])
      
      conn = get(conn, ~p"/api/v1/expenses/#{expense.id}/allocations")
      
      response = json_response(conn, 200)["data"]
      assert length(response) == 1
      assert List.first(response)["attributes"]["ratio"] == "100"
    end
  end

  describe "monthly_summary" do
    test "returns monthly summary", %{conn: conn} do
      Expenses.create_expense(
        Map.merge(@create_attrs, %{amount: "10000", frequency: "monthly"})
      )
      Expenses.create_expense(
        Map.merge(@create_attrs, %{amount: "30000", frequency: "quarterly"})
      )
      
      conn = get(conn, ~p"/api/v1/expenses/monthly_summary")
      
      response = json_response(conn, 200)["data"]
      assert response["monthly_total"]
      assert response["yearly_total"]
      assert response["reduction_potential"]
    end

    test "filters summary by category", %{conn: conn} do
      Expenses.create_expense(
        Map.merge(@create_attrs, %{amount: "10000", category: "fixed"})
      )
      Expenses.create_expense(
        Map.merge(@create_attrs, %{amount: "20000", category: "variable"})
      )
      
      conn = get(conn, ~p"/api/v1/expenses/monthly_summary?category=fixed")
      
      response = json_response(conn, 200)["data"]
      assert response["monthly_total"] == "10000"
    end
  end

  describe "optimization_suggestions" do
    test "returns optimization suggestions", %{conn: conn} do
      # 削減可能な経費
      Expenses.create_expense(
        Map.merge(@create_attrs, %{
          is_reducible: true,
          reduction_potential: 50,
          amount: "100000"
        })
      )
      
      # 契約終了予定
      Expenses.create_expense(
        Map.merge(@create_attrs, %{
          contract_end_date: Date.add(Date.utc_today(), 10)
        })
      )
      
      conn = get(conn, ~p"/api/v1/expenses/optimization")
      
      response = json_response(conn, 200)["data"]
      assert response["reducible_expenses"]
      assert response["expiring_contracts"]
      assert response["suggestions"]
      assert response["potential_savings"]
    end
  end

  describe "expiring_contracts" do
    test "returns expiring contracts", %{conn: conn} do
      Expenses.create_expense(
        Map.merge(@create_attrs, %{
          vendor: "Soon to Expire",
          contract_end_date: Date.add(Date.utc_today(), 15)
        })
      )
      Expenses.create_expense(
        Map.merge(@create_attrs, %{
          vendor: "Later",
          contract_end_date: Date.add(Date.utc_today(), 60)
        })
      )
      
      conn = get(conn, ~p"/api/v1/expenses/expiring?days=30")
      
      response = json_response(conn, 200)["data"]
      assert length(response) == 1
      assert List.first(response)["attributes"]["vendor"] == "Soon to Expire"
    end
  end

  # Helper functions
  defp create_project do
    Projects.create_project(%{
      name: "Test Project #{System.unique_integer()}",
      status: "active",
      contract_type: "fixed",
      monthly_revenue: "100000",
      start_date: Date.utc_today()
    })
  end
end
