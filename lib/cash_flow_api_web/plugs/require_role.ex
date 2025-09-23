defmodule CashFlowApiWeb.Plugs.RequireRole do
  @moduledoc """
  特定の役割を要求するプラグ。
  AuthPlugの後に使用する。
  
  ## 使用例
  
      pipeline :admin_only do
        plug CashFlowApiWeb.Plugs.Auth
        plug CashFlowApiWeb.Plugs.RequireRole, role: :admin
      end
      
      pipeline :analyst_or_above do
        plug CashFlowApiWeb.Plugs.Auth
        plug CashFlowApiWeb.Plugs.RequireRole, role: :analyst
      end
  """
  import Plug.Conn
  require Logger
  
  alias CashFlowApi.Auth.Policy
  
  @behaviour Plug
  
  @impl true
  def init(opts) do
    case Keyword.fetch(opts, :role) do
      {:ok, role} -> 
        %{role: role, allow_superior: Keyword.get(opts, :allow_superior, true)}
      
      :error ->
        raise ArgumentError, "RequireRole plug requires :role option"
    end
  end
  
  @impl true
  def call(conn, %{role: required_role, allow_superior: allow_superior}) do
    current_user = conn.assigns[:current_user]
    
    cond do
      # 認証されていない場合
      is_nil(current_user) ->
        unauthorized(conn, "Authentication required")
      
      # 権限チェック
      has_required_role?(current_user, required_role, allow_superior) ->
        conn
      
      # 権限不足
      true ->
        forbidden(conn, "Insufficient permissions. Required role: #{required_role}")
    end
  end
  
  defp has_required_role?(user, required_role, allow_superior) do
    current_role = Policy.get_role(user)
    
    if allow_superior do
      # 上位役割も許可
      current_role == required_role || 
        Policy.is_superior_role?(current_role, required_role)
    else
      # 厳密に指定役割のみ
      current_role == required_role
    end
  end
  
  defp unauthorized(conn, message) do
    conn
    |> put_status(:unauthorized)
    |> Phoenix.Controller.put_view(json: CashFlowApiWeb.ErrorJSON)
    |> Phoenix.Controller.render(:error, %{
      status: 401,
      code: "unauthorized",
      message: message
    })
    |> halt()
  end
  
  defp forbidden(conn, message) do
    conn
    |> put_status(:forbidden)
    |> Phoenix.Controller.put_view(json: CashFlowApiWeb.ErrorJSON)
    |> Phoenix.Controller.render(:error, %{
      status: 403,
      code: "forbidden",
      message: message
    })
    |> halt()
  end
end
