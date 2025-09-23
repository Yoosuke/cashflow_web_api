defmodule CashFlowApiWeb.ErrorJSON do
  @moduledoc """
  エラーレスポンスのJSON表現。
  """
  
  @doc """
  Changesetエラー。
  """
  def changeset(%{changeset: changeset}) do
    %{
      errors: translate_changeset_errors(changeset)
    }
  end
  
  @doc """
  Not foundエラー。
  """
  def not_found(_) do
    %{
      errors: [
        %{
          status: "404",
          code: "not_found",
          title: "Not found",
          detail: "The requested resource could not be found"
        }
      ]
    }
  end
  
  @doc """
  Forbiddenエラー。
  """
  def forbidden(_) do
    %{
      errors: [
        %{
          status: "403",
          code: "forbidden",
          title: "Forbidden",
          detail: "You don't have permission to access this resource"
        }
      ]
    }
  end
  
  @doc """
  Unauthorizedエラー。
  """
  def unauthorized(_) do
    %{
      errors: [
        %{
          status: "401",
          code: "unauthorized",
          title: "Unauthorized",
          detail: "Authentication required"
        }
      ]
    }
  end
  
  @doc """
  Bad requestエラー。
  """
  def bad_request(_) do
    %{
      errors: [
        %{
          status: "400",
          code: "bad_request",
          title: "Bad request",
          detail: "The request could not be understood or was missing required parameters"
        }
      ]
    }
  end
  
  @doc """
  Internal server error。
  """
  def internal_server_error(_) do
    %{
      errors: [
        %{
          status: "500",
          code: "internal_server_error",
          title: "Internal server error",
          detail: "An unexpected error occurred"
        }
      ]
    }
  end
  
  @doc """
  汎用エラー。
  """
  def error(%{reason: reason}) when is_atom(reason) do
    %{
      errors: [
        %{
          status: "422",
          code: to_string(reason),
          title: "Processing error",
          detail: humanize_error(reason)
        }
      ]
    }
  end
  
  def error(%{message: message}) when is_binary(message) do
    %{
      errors: [
        %{
          status: "422",
          code: "processing_error",
          title: "Processing error",
          detail: message
        }
      ]
    }
  end
  
  def error(%{error: error_map}) when is_map(error_map) do
    %{
      errors: [
        Map.merge(
          %{
            status: "422",
            code: "processing_error",
            title: "Processing error"
          },
          error_map
        )
      ]
    }
  end
  
  def error(%{status: status, code: code, message: message, details: details}) do
    %{
      errors: [
        %{
          status: to_string(status),
          code: code,
          title: message,
          detail: details
        }
      ]
    }
  end
  
  # デフォルトのエラーハンドラ（Phoenix標準）
  def render(template, _assigns) do
    %{
      errors: [
        %{
          status: status_from_template(template),
          code: template_to_code(template),
          title: Phoenix.Controller.status_message_from_template(template),
          detail: "An error occurred"
        }
      ]
    }
  end
  
  # プライベートヘルパー関数
  
  defp translate_changeset_errors(changeset) do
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
  
  defp humanize_error(error) when is_atom(error) do
    error
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end
  
  defp status_from_template(template) do
    template
    |> to_string()
    |> String.split(".")
    |> hd()
  end
  
  defp template_to_code(template) do
    template
    |> to_string()
    |> String.split(".")
    |> hd()
    |> String.replace(~r/\d+/, "")
  end
end
