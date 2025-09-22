defmodule CashFlowApiWeb.OpenApiController do
  @moduledoc """
  OpenAPI仕様書を提供するコントローラー。
  """
  use CashFlowApiWeb, :controller

  def spec(conn, _params) do
    spec_path = Path.join(:code.priv_dir(:cash_flow_api), "openapi/openapi.yml")
    
    case File.read(spec_path) do
      {:ok, content} ->
        conn
        |> put_resp_content_type("application/x-yaml")
        |> send_resp(200, content)
        
      {:error, _reason} ->
        conn
        |> put_status(404)
        |> json(%{error: "OpenAPI specification not found"})
    end
  end
end
