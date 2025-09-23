defmodule CashFlowApiWeb.Plugs.Auth do
  @moduledoc """
  JWT認証プラグ。
  Authorization: Bearer <token> ヘッダーからトークンを取得し検証。
  
  ## 使用例
  
      # ルーター内で使用
      pipeline :authenticated do
        plug CashFlowApiWeb.Plugs.Auth
      end
      
      # 特定のアクションをスキップ
      pipeline :optional_auth do
        plug CashFlowApiWeb.Plugs.Auth, optional: true
      end
      
      # 特定の役割を要求
      pipeline :admin_only do
        plug CashFlowApiWeb.Plugs.Auth
        plug CashFlowApiWeb.Plugs.RequireRole, role: :admin
      end
  """
  import Plug.Conn
  require Logger
  
  alias CashFlowApi.Auth.Token
  alias CashFlowApi.Auth.Policy
  
  @behaviour Plug
  
  @impl true
  def init(opts), do: opts
  
  @impl true
  def call(conn, opts) do
    optional = Keyword.get(opts, :optional, false)
    
    with {:ok, token} <- extract_token(conn),
         {:ok, claims} <- Token.verify(token) do
      conn
      |> assign(:current_user, claims)
      |> assign(:user_id, claims["sub"])
      |> assign(:user_role, claims["role"])
      |> assign(:authenticated, true)
      |> put_user_in_logger(claims["sub"])
    else
      {:error, _reason} when optional == true ->
        # オプショナル認証の場合はエラーでも続行
        conn
        |> assign(:current_user, nil)
        |> assign(:user_id, nil)
        |> assign(:user_role, nil)
        |> assign(:authenticated, false)
      
      {:error, reason} ->
        handle_auth_error(conn, reason)
    end
  end
  
  defp extract_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token | _] -> 
        {:ok, token}
      
      ["bearer " <> token | _] ->
        # 小文字のbearerも許容
        {:ok, token}
      
      [_invalid | _] ->
        {:error, :invalid_authorization_header}
      
      [] ->
        {:error, :missing_authorization_header}
    end
  end
  
  defp handle_auth_error(conn, reason) do
    {status, message, details} = format_error(reason)
    
    Logger.warning("Authentication failed: #{inspect(reason)}")
    
    conn
    |> put_status(status)
    |> Phoenix.Controller.put_view(json: CashFlowApiWeb.ErrorJSON)
    |> Phoenix.Controller.render(:error, %{
      status: status,
      code: to_string(reason),
      message: message,
      details: details
    })
    |> halt()
  end
  
  defp format_error(reason) do
    case reason do
      :token_expired ->
        {401, "Authentication token has expired", "Please refresh your token"}
      
      :invalid_signature ->
        {401, "Invalid token signature", "The token signature could not be verified"}
      
      :invalid_token ->
        {401, "Invalid authentication token", "The provided token is malformed or invalid"}
      
      :missing_authorization_header ->
        {401, "Authentication required", "Authorization header is missing"}
      
      :invalid_authorization_header ->
        {401, "Invalid authorization header", "Authorization header must be in format: Bearer <token>"}
      
      :token_not_yet_valid ->
        {401, "Token not yet valid", "The token will be valid in the future"}
      
      :invalid_issuer ->
        {401, "Invalid token issuer", "The token was issued by an unauthorized source"}
      
      :invalid_audience ->
        {401, "Invalid token audience", "The token is not intended for this service"}
      
      _ ->
        {401, "Authentication failed", to_string(reason)}
    end
  end
  
  defp put_user_in_logger(conn, user_id) do
    Logger.metadata(user_id: user_id)
    conn
  end
  
  @doc """
  現在のユーザーがリソースにアクセスできるか確認。
  
  ## 例
  
      if Auth.can?(conn, :update, project) do
        # 更新処理
      else
        # 権限エラー
      end
  """
  def can?(conn, action, resource) do
    user = conn.assigns[:current_user]
    Policy.can?(user, action, resource)
  end
  
  @doc """
  認証が必要なエンドポイントで、現在のユーザーを取得。
  
  ## 例
  
      user = Auth.current_user(conn)
  """
  def current_user(conn) do
    conn.assigns[:current_user]
  end
  
  @doc """
  認証済みかチェック。
  
  ## 例
  
      if Auth.authenticated?(conn) do
        # 認証済み処理
      end
  """
  def authenticated?(conn) do
    conn.assigns[:authenticated] == true
  end
  
  @doc """
  現在のユーザーの役割を取得。
  
  ## 例
  
      role = Auth.get_role(conn)
  """
  def get_role(conn) do
    conn.assigns[:user_role]
  end
  
  @doc """
  特定の役割を持っているかチェック。
  
  ## 例
  
      if Auth.has_role?(conn, :admin) do
        # 管理者限定処理
      end
  """
  def has_role?(conn, required_role) do
    current_role = get_role(conn)
    Policy.normalize_role(current_role) == required_role ||
      Policy.is_superior_role?(Policy.normalize_role(current_role), required_role)
  end
end
