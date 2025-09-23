defmodule CashFlowApiWeb.ErrorHelpers do
  @moduledoc """
  エラーハンドリングのヘルパー関数。
  """
  
  import Plug.Conn
  import Phoenix.Controller, only: [json: 2]
  
  @doc """
  エラーレスポンスをレンダリング。
  """
  def render_error(conn, status, code, message, details \\ nil) do
    error_body = %{
      errors: [
        build_error(status, code, message, details)
      ]
    }
    
    conn
    |> put_status(status)
    |> json(error_body)
  end
  
  @doc """
  複数のエラーをレンダリング。
  """
  def render_errors(conn, status, errors) when is_list(errors) do
    error_body = %{
      errors: errors
    }
    
    conn
    |> put_status(status)
    |> json(error_body)
  end
  
  @doc """
  Changesetエラーをレンダリング。
  """
  def render_changeset_errors(conn, changeset) do
    errors = translate_changeset_errors(changeset)
    
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{errors: errors})
  end
  
  @doc """
  エラーオブジェクトを構築。
  """
  def build_error(status, code, message, details \\ nil) do
    error = %{
      status: to_string(extract_status_code(status)),
      code: to_string(code),
      title: message
    }
    
    if details do
      Map.put(error, :detail, details)
    else
      error
    end
  end
  
  @doc """
  Changesetエラーを変換。
  """
  def translate_changeset_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
    |> Enum.flat_map(fn {field, messages} ->
      Enum.map(messages, fn message ->
        %{
          status: "422",
          code: "validation_error",
          title: "Validation error",
          detail: "#{field}: #{message}",
          source: %{
            pointer: "/data/attributes/#{field}"
          }
        }
      end)
    end)
  end
  
  @doc """
  認証エラーをレンダリング。
  """
  def render_auth_error(conn, reason \\ :unauthorized) do
    {status, message, details} = auth_error_details(reason)
    render_error(conn, status, reason, message, details)
  end
  
  @doc """
  権限エラーをレンダリング。
  """
  def render_permission_error(conn, resource \\ nil) do
    details = if resource do
      "You don't have permission to access #{resource}"
    else
      "You don't have permission to perform this action"
    end
    
    render_error(conn, :forbidden, :forbidden, "Access forbidden", details)
  end
  
  @doc """
  Not foundエラーをレンダリング。
  """
  def render_not_found(conn, resource \\ "Resource") do
    render_error(
      conn,
      :not_found,
      :not_found,
      "Not found",
      "#{resource} not found"
    )
  end
  
  @doc """
  バリデーションエラーをレンダリング。
  """
  def render_validation_error(conn, field, message) do
    error = %{
      status: "422",
      code: "validation_error",
      title: "Validation error",
      detail: "#{field}: #{message}",
      source: %{
        pointer: "/data/attributes/#{field}"
      }
    }
    
    render_errors(conn, :unprocessable_entity, [error])
  end
  
  # プライベートヘルパー
  
  defp extract_status_code(status) when is_integer(status), do: status
  defp extract_status_code(status) when is_atom(status) do
    Plug.Conn.Status.code(status)
  end
  defp extract_status_code(_), do: 500
  
  defp auth_error_details(reason) do
    case reason do
      :token_expired ->
        {401, "Authentication token has expired", "Please refresh your token"}
      
      :invalid_signature ->
        {401, "Invalid token signature", "The token signature could not be verified"}
      
      :invalid_token ->
        {401, "Invalid authentication token", "The provided token is malformed or invalid"}
      
      :missing_authorization ->
        {401, "Authentication required", "Authorization header is missing"}
      
      :invalid_authorization ->
        {401, "Invalid authorization header", "Authorization header must be in format: Bearer <token>"}
      
      _ ->
        {401, "Authentication failed", to_string(reason)}
    end
  end
end
