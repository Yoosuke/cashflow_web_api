defmodule CashFlowApiWeb.ApiController do
  @moduledoc """
  Base controller with common API functionality
  """

  import Plug.Conn

  def render_json(conn, data) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(200, Jason.encode!(data))
  end

  def render_error(conn, status, code, detail) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status, Jason.encode!(%{
      errors: [
        %{
          status: to_string(status),
          code: code,
          title: error_title(code),
          detail: detail
        }
      ]
    }))
  end

  defp error_title(code) do
    %{
      "invalid_param" => "Invalid Parameter",
      "not_found" => "Resource Not Found",
      "unauthorized" => "Unauthorized",
      "forbidden" => "Forbidden"
    }[code] || "Error"
  end
end
