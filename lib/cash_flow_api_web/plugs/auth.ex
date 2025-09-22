defmodule CashFlowApiWeb.Plugs.Auth do
  @moduledoc """
  JWT認証プラグ。
  Authorization: Bearer <token> ヘッダーからトークンを取得し検証。
  """
  import Plug.Conn
  require Logger
  
  @behaviour Plug
  
  @impl true
  def init(opts), do: opts
  
  @impl true
  def call(conn, _opts) do
    with {:ok, token} <- extract_token(conn),
         {:ok, claims} <- verify_token(token) do
      conn
      |> assign(:current_user, claims)
      |> assign(:user_id, claims["sub"])
      |> put_user_in_logger(claims["sub"])
    else
      {:error, reason} ->
        Logger.warning("Authentication failed: #{inspect(reason)}")
        
        conn
        |> put_status(:unauthorized)
        |> Phoenix.Controller.put_view(json: CashFlowApiWeb.ErrorJSON)
        |> Phoenix.Controller.render(:error,
          status: 401,
          message: "Authentication required",
          details: reason
        )
        |> halt()
    end
  end
  
  defp extract_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token | _] -> {:ok, token}
      _ -> {:error, "Missing or invalid Authorization header"}
    end
  end
  
  defp verify_token(token) do
    secret = Application.get_env(:cash_flow_api, :jwt_secret)
    algorithm = Application.get_env(:cash_flow_api, :jwt_algorithm, "HS256")
    
    signer = Joken.Signer.create(algorithm, secret)
    
    case Joken.verify_and_validate(
           %{},
           token,
           signer,
           [exp: true]
         ) do
      {:ok, claims} ->
        {:ok, claims}
        
      {:error, reason} ->
        {:error, format_error(reason)}
    end
  end
  
  defp format_error(:token_expired), do: "Token has expired"
  defp format_error(:invalid_signature), do: "Invalid token signature"
  defp format_error(_), do: "Invalid token"
  
  defp put_user_in_logger(conn, user_id) do
    Logger.metadata(user_id: user_id)
    conn
  end
end
