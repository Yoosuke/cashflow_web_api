defmodule CashFlowApiWeb.ProjectController do
  @moduledoc """
  Controller for managing projects.
  Handles CRUD operations for project revenue management.
  """
  use CashFlowApiWeb, :controller
  use OpenApiSpex.ControllerSpecs
  
  alias CashFlowApiWeb.Schemas.{ProjectSchemas, CommonSchemas}
  alias OpenApiSpex.Schema
  
  tags ["Projects"]
  security [%{"BearerAuth" => []}]
  
  operation :index,
    summary: "List projects",
    parameters: [
      page_size: [in: :query, schema: %Schema{type: :integer, default: 20}],
      cursor: [in: :query, schema: %Schema{type: :string}],
      "filter[status]": [in: :query, schema: %Schema{type: :string, enum: ["active", "pending", "completed", "paused"]}],
      "filter[client]": [in: :query, schema: %Schema{type: :string}],
      "filter[start_date_from]": [in: :query, schema: %Schema{type: :string, format: :date}],
      "filter[start_date_to]": [in: :query, schema: %Schema{type: :string, format: :date}],
      sort: [in: :query, schema: %Schema{type: :string}]
    ],
    responses: [
      ok: {"Projects list", "application/json", ProjectSchemas.ProjectListResponse}
    ]
    
  def index(conn, _params) do
    # TODO: Implement actual logic in Issue #6
    projects_data = []
    
    json(conn, %{
      data: projects_data,
      meta: %{
        has_more: false,
        next_cursor: nil,
        total: 0
      }
    })
  end
  
  operation :show,
    summary: "Get project by ID",
    parameters: [
      id: [in: :path, schema: %Schema{type: :string, format: :uuid}]
    ],
    responses: [
      ok: {"Project details", "application/json", ProjectSchemas.ProjectResponse},
      not_found: {"Project not found", "application/json", CommonSchemas.Error}
    ]
    
  def show(conn, %{"id" => _id}) do
    # TODO: Implement in Issue #6
    send_resp(conn, 404, Jason.encode!(%{
      errors: [%{status: "404", code: "not_found", title: "Project not found"}]
    }))
  end
  
  operation :create,
    summary: "Create a new project",
    request_body: {"Project data", "application/json", ProjectSchemas.ProjectInput, required: true},
    responses: [
      created: {"Project created", "application/json", ProjectSchemas.ProjectResponse},
      unprocessable_entity: {"Validation error", "application/json", CommonSchemas.Error}
    ]
    
  def create(conn, _params) do
    # TODO: Implement in Issue #6
    send_resp(conn, 501, Jason.encode!(%{
      errors: [%{status: "501", code: "not_implemented", title: "Not implemented yet"}]
    }))
  end
  
  operation :update,
    summary: "Update project",
    parameters: [
      id: [in: :path, schema: %Schema{type: :string, format: :uuid}]
    ],
    request_body: {"Project data", "application/json", ProjectSchemas.ProjectInput, required: true},
    responses: [
      ok: {"Project updated", "application/json", ProjectSchemas.ProjectResponse},
      not_found: {"Project not found", "application/json", CommonSchemas.Error}
    ]
    
  def update(conn, %{"id" => _id}) do
    # TODO: Implement in Issue #6
    send_resp(conn, 501, Jason.encode!(%{
      errors: [%{status: "501", code: "not_implemented", title: "Not implemented yet"}]
    }))
  end
  
  operation :delete,
    summary: "Delete project",
    parameters: [
      id: [in: :path, schema: %Schema{type: :string, format: :uuid}]
    ],
    responses: [
      no_content: "Project deleted",
      not_found: {"Project not found", "application/json", CommonSchemas.Error}
    ]
    
  def delete(conn, %{"id" => _id}) do
    # TODO: Implement in Issue #6
    send_resp(conn, 204, "")
  end
end
