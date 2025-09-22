defmodule CashFlowApiWeb.ToolController do
  @moduledoc """
  Controller for managing tools and ROI calculations.
  """
  use CashFlowApiWeb, :controller
  use OpenApiSpex.ControllerSpecs
  
  tags ["Tools"]
  security [%{"BearerAuth" => []}]
  
  def index(conn, _params) do
    json(conn, %{
      data: [],
      meta: %{has_more: false, next_cursor: nil, total: 0}
    })
  end
  
  def show(conn, %{"id" => _id}) do
    send_resp(conn, 404, Jason.encode!(%{
      errors: [%{status: "404", code: "not_found", title: "Tool not found"}]
    }))
  end
  
  def create(conn, _params) do
    send_resp(conn, 501, Jason.encode!(%{
      errors: [%{status: "501", code: "not_implemented", title: "Not implemented yet"}]
    }))
  end
  
  def update(conn, %{"id" => _id}) do
    send_resp(conn, 501, Jason.encode!(%{
      errors: [%{status: "501", code: "not_implemented", title: "Not implemented yet"}]
    }))
  end
  
  def delete(conn, %{"id" => _id}) do
    send_resp(conn, 204, "")
  end
end
