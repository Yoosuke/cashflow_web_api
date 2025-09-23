defmodule CashFlowApiWeb.FundingControllerTest do
  use CashFlowApiWeb.ConnCase

  alias CashFlowApi.Financing.{Financings, Funding}
  alias CashFlowApi.Auth.Token

  @create_attrs %{
    type: "loan",
    source: "A銀行",
    amount: "1000000",
    date: "2025-10-01",
    status: "received",
    interest_rate: "3.5",
    repayment_period: 12,
    conditions: "特別条件",
    notes: "備考"
  }

  @update_attrs %{
    status: "pending",
    amount: "1500000",
    interest_rate: "4.0"
  }

  @invalid_attrs %{
    type: nil,
    source: nil,
    amount: nil,
    date: nil,
    status: nil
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
    test "lists all fundings", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/fundings")
      
      assert json_response(conn, 200)["data"] == []
      assert json_response(conn, 200)["meta"]["total"] == 0
    end

    test "lists fundings with filters", %{conn: conn} do
      # テストデータを作成
      {:ok, loan} = Financings.create_funding(
        Map.merge(@create_attrs, %{type: "loan", status: "received"})
      )
      {:ok, _grant} = Financings.create_funding(
        Map.merge(@create_attrs, %{
          type: "grant",
          status: "pending",
          interest_rate: nil,
          repayment_period: nil
        })
      )

      # typeフィルタでloanのみ取得
      conn = get(conn, ~p"/api/v1/fundings?filter[type]=loan")
      
      assert [funding] = json_response(conn, 200)["data"]
      assert funding["id"] == loan.id
      assert funding["type"] == "loan"
    end

    test "lists fundings with sorting", %{conn: conn} do
      {:ok, funding1} = Financings.create_funding(
        Map.merge(@create_attrs, %{amount: "100000", date: "2025-01-01"})
      )
      {:ok, funding2} = Financings.create_funding(
        Map.merge(@create_attrs, %{amount: "200000", date: "2025-02-01"})
      )

      # 日付の降順でソート
      conn = get(conn, ~p"/api/v1/fundings?sort=-date")
      
      response = json_response(conn, 200)["data"]
      assert [first, second] = response
      assert first["id"] == funding2.id
      assert second["id"] == funding1.id
    end

    test "lists fundings with pagination", %{conn: conn} do
      # 5件のデータを作成
      for i <- 1..5 do
        Financings.create_funding(
          Map.merge(@create_attrs, %{source: "Source #{i}"})
        )
      end

      # 2件ずつ取得
      conn = get(conn, ~p"/api/v1/fundings?page[size]=2")
      
      response = json_response(conn, 200)
      assert length(response["data"]) == 2
      assert response["meta"]["has_more"] == true
    end

    test "requires authentication", %{conn: conn} do
      conn = 
        conn
        |> delete_req_header("authorization")
        |> get(~p"/api/v1/fundings")
      
      assert json_response(conn, 401)["errors"]
    end
  end

  describe "show" do
    test "shows a specific funding", %{conn: conn} do
      {:ok, funding} = Financings.create_funding(@create_attrs)
      
      conn = get(conn, ~p"/api/v1/fundings/#{funding.id}")
      
      response = json_response(conn, 200)["data"]
      assert response["id"] == funding.id
      assert response["attributes"]["source"] == "A銀行"
      assert response["attributes"]["amount"] == "1000000"
    end

    test "returns 404 for non-existent funding", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/fundings/#{Ecto.UUID.generate()}")
      
      assert json_response(conn, 404)["errors"]
    end
  end

  describe "create" do
    test "creates funding with valid data", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/fundings", funding: @create_attrs)
      
      assert %{"id" => id} = json_response(conn, 201)["data"]
      assert response = json_response(conn, 201)["data"]
      
      assert response["type"] == "loan"
      assert response["attributes"]["source"] == "A銀行"
      assert response["attributes"]["amount"] == "1000000"
      assert response["attributes"]["status"] == "received"
      
      # 月次返済額が計算されていることを確認
      assert response["attributes"]["monthly_payment"]
      
      # Locationヘッダーが設定されていることを確認
      assert [location] = get_resp_header(conn, "location")
      assert location == "/api/v1/fundings/#{id}"
    end

    test "creates investment funding without loan fields", %{conn: conn} do
      attrs = %{
        type: "investment",
        source: "VC Fund",
        amount: "5000000",
        date: "2025-10-01",
        status: "received"
      }
      
      conn = post(conn, ~p"/api/v1/fundings", funding: attrs)
      
      response = json_response(conn, 201)["data"]
      assert response["type"] == "investment"
      assert is_nil(response["attributes"]["interest_rate"])
      assert is_nil(response["attributes"]["repayment_period"])
      assert is_nil(response["attributes"]["monthly_payment"])
    end

    test "returns error for invalid data", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/fundings", funding: @invalid_attrs)
      
      assert json_response(conn, 422)["errors"]
    end

    test "loan requires interest_rate and repayment_period", %{conn: conn} do
      attrs = Map.drop(@create_attrs, ["interest_rate", "repayment_period"])
      
      conn = post(conn, ~p"/api/v1/fundings", funding: attrs)
      
      errors = json_response(conn, 422)["errors"]
      assert Enum.any?(errors, &(&1["field"] == "interest_rate"))
      assert Enum.any?(errors, &(&1["field"] == "repayment_period"))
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
        |> post(~p"/api/v1/fundings", funding: @create_attrs)
      
      assert json_response(conn, 403)["errors"]
    end
  end

  describe "update" do
    test "updates funding with valid data", %{conn: conn} do
      {:ok, funding} = Financings.create_funding(@create_attrs)
      
      conn = put(conn, ~p"/api/v1/fundings/#{funding.id}", funding: @update_attrs)
      
      response = json_response(conn, 200)["data"]
      assert response["id"] == funding.id
      assert response["attributes"]["status"] == "pending"
      assert response["attributes"]["amount"] == "1500000"
      assert response["attributes"]["interest_rate"] == "4.0"
    end

    test "returns error for invalid data", %{conn: conn} do
      {:ok, funding} = Financings.create_funding(@create_attrs)
      
      conn = put(conn, ~p"/api/v1/fundings/#{funding.id}", funding: @invalid_attrs)
      
      assert json_response(conn, 422)["errors"]
    end

    test "returns 404 for non-existent funding", %{conn: conn} do
      conn = put(
        conn,
        ~p"/api/v1/fundings/#{Ecto.UUID.generate()}",
        funding: @update_attrs
      )
      
      assert json_response(conn, 404)["errors"]
    end
  end

  describe "delete" do
    test "deletes funding", %{conn: conn} do
      {:ok, funding} = Financings.create_funding(@create_attrs)
      
      conn = delete(conn, ~p"/api/v1/fundings/#{funding.id}")
      
      assert response(conn, 204)
      
      # 削除されたことを確認
      conn = get(conn, ~p"/api/v1/fundings/#{funding.id}")
      assert json_response(conn, 404)["errors"]
    end

    test "returns 404 for non-existent funding", %{conn: conn} do
      conn = delete(conn, ~p"/api/v1/fundings/#{Ecto.UUID.generate()}")
      
      assert json_response(conn, 404)["errors"]
    end
  end

  describe "repayment_schedule" do
    test "returns repayment schedule for loan", %{conn: conn} do
      {:ok, funding} = Financings.create_funding(@create_attrs)
      
      conn = get(conn, ~p"/api/v1/fundings/#{funding.id}/repayment_schedule")
      
      response = json_response(conn, 200)["data"]
      assert response["funding_id"] == funding.id
      assert response["type"] == "loan"
      assert length(response["schedule"]) == 12
      
      # スケジュールの最初のアイテムを確認
      [first | _] = response["schedule"]
      assert first["period"] == 1
      assert first["payment"]
      assert first["principal"]
      assert first["interest"]
      assert first["balance"]
    end

    test "returns error for non-loan funding", %{conn: conn} do
      {:ok, funding} = Financings.create_funding(%{
        type: "grant",
        source: "政府補助金",
        amount: "500000",
        date: "2025-10-01",
        status: "received"
      })
      
      conn = get(conn, ~p"/api/v1/fundings/#{funding.id}/repayment_schedule")
      
      assert json_response(conn, 400)["errors"]
    end
  end

  describe "update_status" do
    test "updates funding status", %{conn: conn} do
      {:ok, funding} = Financings.create_funding(
        Map.put(@create_attrs, "status", "planned")
      )
      
      conn = post(
        conn,
        ~p"/api/v1/fundings/#{funding.id}/update_status",
        status: "received"
      )
      
      response = json_response(conn, 200)["data"]
      assert response["attributes"]["status"] == "received"
    end

    test "returns error for invalid status", %{conn: conn} do
      {:ok, funding} = Financings.create_funding(@create_attrs)
      
      conn = post(
        conn,
        ~p"/api/v1/fundings/#{funding.id}/update_status",
        status: "invalid"
      )
      
      assert json_response(conn, 400)["errors"]
    end
  end

  describe "stats" do
    test "returns funding statistics", %{conn: conn} do
      # テストデータを作成
      Financings.create_funding(
        Map.merge(@create_attrs, %{amount: "1000000", status: "received"})
      )
      Financings.create_funding(
        Map.merge(@create_attrs, %{amount: "2000000", status: "received"})
      )
      Financings.create_funding(
        Map.merge(@create_attrs, %{amount: "500000", status: "pending"})
      )
      
      conn = get(conn, ~p"/api/v1/fundings/stats")
      
      response = json_response(conn, 200)["data"]
      assert response["total_funding"] == "3000000"
      assert response["monthly_repayments"]
    end

    test "filters stats by date range", %{conn: conn} do
      Financings.create_funding(
        Map.merge(@create_attrs, %{
          amount: "1000000",
          status: "received",
          date: "2025-01-15"
        })
      )
      Financings.create_funding(
        Map.merge(@create_attrs, %{
          amount: "2000000",
          status: "received",
          date: "2025-02-15"
        })
      )
      
      conn = get(conn, ~p"/api/v1/fundings/stats?from=2025-01-01&to=2025-01-31")
      
      response = json_response(conn, 200)["data"]
      assert response["total_funding"] == "1000000"
    end
  end
end
