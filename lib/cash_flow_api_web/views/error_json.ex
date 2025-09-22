defmodule CashFlowApiWeb.ErrorJSON do
  @moduledoc """
  エラーレスポンスのJSON形式を定義。
  JSON:API準拠のエラー形式を返す。
  """

  # デフォルトのエラーハンドラ
  def render("error.json", %{status: status, message: message} = assigns) do
    %{
      errors: [
        %{
          status: to_string(status),
          code: assigns[:code] || error_code_from_status(status),
          title: message,
          detail: assigns[:details] || message,
          source: assigns[:source]
        }
      ]
    }
  end

  # 404エラー
  def render("404.json", _assigns) do
    %{
      errors: [
        %{
          status: "404",
          code: "not_found",
          title: "Not Found",
          detail: "The requested resource could not be found"
        }
      ]
    }
  end

  # 500エラー
  def render("500.json", _assigns) do
    %{
      errors: [
        %{
          status: "500",
          code: "internal_server_error",
          title: "Internal Server Error",
          detail: "An unexpected error occurred"
        }
      ]
    }
  end

  # Changesetエラー（バリデーションエラー）
  def render("changeset.json", %{changeset: changeset}) do
    errors =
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
            title: "Validation Error",
            detail: message,
            source: %{
              pointer: "/data/attributes/#{field}"
            }
          }
        end)
      end)

    %{errors: errors}
  end

  # フォールバック
  def render(template, _assigns) do
    %{
      errors: [
        %{
          status: "500",
          code: "internal_server_error",
          title: "Internal Server Error",
          detail: "Template #{template} not found"
        }
      ]
    }
  end

  defp error_code_from_status(400), do: "bad_request"
  defp error_code_from_status(401), do: "unauthorized"
  defp error_code_from_status(403), do: "forbidden"
  defp error_code_from_status(404), do: "not_found"
  defp error_code_from_status(409), do: "conflict"
  defp error_code_from_status(422), do: "unprocessable_entity"
  defp error_code_from_status(429), do: "too_many_requests"
  defp error_code_from_status(_), do: "error"
end
