defmodule CashFlowApiWeb.FallbackController do
  @moduledoc """
  Action Fallbackコントローラ。
  
  コントローラアクションからのエラーレスポンスを統一的に処理。
  """
  use CashFlowApiWeb, :controller
  
  alias CashFlowApiWeb.ErrorJSON
  require Logger
  
  # Ecto Changesetエラー
  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    conn
    |> put_status(:unprocessable_entity)
    |> put_view(json: ErrorJSON)
    |> render(:changeset, changeset: changeset)
  end
  
  # Not foundエラー
  def call(conn, {:error, :not_found}) do
    conn
    |> put_status(:not_found)
    |> put_view(json: ErrorJSON)
    |> render(:not_found)
  end
  
  # 権限エラー
  def call(conn, {:error, :forbidden}) do
    conn
    |> put_status(:forbidden)
    |> put_view(json: ErrorJSON)
    |> render(:forbidden)
  end
  
  # 認証エラー
  def call(conn, {:error, :unauthorized}) do
    conn
    |> put_status(:unauthorized)
    |> put_view(json: ErrorJSON)
    |> render(:unauthorized)
  end
  
  # Bad requestエラー
  def call(conn, {:error, :bad_request}) do
    conn
    |> put_status(:bad_request)
    |> put_view(json: ErrorJSON)
    |> render(:bad_request)
  end
  
  # その他のアトムエラー
  def call(conn, {:error, reason}) when is_atom(reason) do
    Logger.warning("Unhandled error: #{inspect(reason)}")
    
    conn
    |> put_status(:unprocessable_entity)
    |> put_view(json: ErrorJSON)
    |> render(:error, reason: reason)
  end
  
  # 文字列エラー
  def call(conn, {:error, message}) when is_binary(message) do
    conn
    |> put_status(:unprocessable_entity)
    |> put_view(json: ErrorJSON)
    |> render(:error, message: message)
  end
  
  # nilレスポンス（削除成功など）
  def call(conn, nil) do
    send_resp(conn, :no_content, "")
  end
  
  # マップエラー
  def call(conn, {:error, %{} = error_map}) do
    conn
    |> put_status(Map.get(error_map, :status, :unprocessable_entity))
    |> put_view(json: ErrorJSON)
    |> render(:error, error: error_map)
  end
  
  # 予期しないエラー
  def call(conn, error) do
    Logger.error("Unexpected error in FallbackController: #{inspect(error)}")
    
    conn
    |> put_status(:internal_server_error)
    |> put_view(json: ErrorJSON)
    |> render(:internal_server_error)
  end
end
