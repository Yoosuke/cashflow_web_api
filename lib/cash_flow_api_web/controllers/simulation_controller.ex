defmodule CashFlowApiWeb.SimulationController do
  @moduledoc """
  Controller for scenario simulations.
  """
  use CashFlowApiWeb, :controller
  use OpenApiSpex.ControllerSpecs
  
  tags ["Simulations"]
  security [%{"BearerAuth" => []}]
  
  def create(conn, _params) do
    # TODO: Implement in Issue #15
    send_resp(conn, 501, Jason.encode!(%{
      errors: [%{status: "501", code: "not_implemented", title: "Not implemented yet"}]
    }))
  end
  
  def show(conn, %{"id" => _id}) do
    # TODO: Implement in Issue #15
    send_resp(conn, 404, Jason.encode!(%{
      errors: [%{status: "404", code: "not_found", title: "Simulation not found"}]
    }))
  end
end
