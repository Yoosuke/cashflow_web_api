defmodule CashFlowApiWeb.ApiSpec do
  @moduledoc """
  OpenAPI specification for the Cash Flow Management API.
  """
  alias OpenApiSpex.{Info, OpenApi, Server, Components}
  alias CashFlowApiWeb.Router

  @behaviour OpenApi

  @impl OpenApi
  def spec do
    %OpenApi{
      info: info(),
      servers: servers(),
      paths: OpenApiSpex.Paths.from_router(Router),
      components: components()
    }
    |> OpenApiSpex.resolve_schema_modules()
  end

  defp info do
    %Info{
      title: "Cash Flow Management API",
      version: "1.0.0",
      description: "API for managing cash flow, projects, funding, expenses, and analytics"
    }
  end

  defp servers do
    [
      %Server{url: "http://localhost:4000/api/v1", description: "Development server"}
    ]
  end

  defp components do
    %Components{
      securitySchemes: %{
        "BearerAuth" => %{
          type: "http",
          scheme: "bearer"
        }
      }
    }
  end
end
