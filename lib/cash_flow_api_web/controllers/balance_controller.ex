defmodule CashFlowApiWeb.BalanceController do
  @moduledoc """
  Controller for managing account balances.
  """
  use CashFlowApiWeb, :controller
  use OpenApiSpex.ControllerSpecs
  
  tags ["Balances"]
  security [%{"BearerAuth" => []}]
  
  def index(conn, _params) do
    json(conn, %{
      data: [],
      meta: %{has_more: false, next_cursor: nil, total: 0}
    })
  end
  
  def show(conn, %{"month" => _month}) do
    send_resp(conn, 404, Jason.encode!(%{
      errors: [%{status: "404", code: "not_found", title: "Balance not found"}]
    }))
  end
end
