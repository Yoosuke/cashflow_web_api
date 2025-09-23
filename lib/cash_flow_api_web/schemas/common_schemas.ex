defmodule CashFlowApiWeb.Schemas.CommonSchemas do
  @moduledoc """
  Common OpenAPI schema definitions used across the API.
  """
  
  alias OpenApiSpex.{Response, Schema}
  
  @doc """
  Unauthorized response
  """
  def unauthorized_response do
    %Response{
      description: "Unauthorized - Missing or invalid authentication",
      content: %{
        "application/json" => %{
          schema: __MODULE__.Error
        }
      }
    }
  end
  
  @doc """
  Forbidden response
  """
  def forbidden_response do
    %Response{
      description: "Forbidden - Insufficient permissions",
      content: %{
        "application/json" => %{
          schema: __MODULE__.Error
        }
      }
    }
  end
  
  @doc """
  Not found response
  """
  def not_found_response do
    %Response{
      description: "Resource not found",
      content: %{
        "application/json" => %{
          schema: __MODULE__.Error
        }
      }
    }
  end
  
  @doc """
  Validation error response
  """
  def validation_error_response do
    %Response{
      description: "Validation failed",
      content: %{
        "application/json" => %{
          schema: __MODULE__.Error
        }
      }
    }
  end
  
  defmodule Error do
    @moduledoc false
    require OpenApiSpex
    alias OpenApiSpex.Schema

    OpenApiSpex.schema(%{
      title: "Error",
      description: "Standard error response",
      type: :object,
      required: [:errors],
      properties: %{
        errors: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            required: [:status, :code, :title],
            properties: %{
              status: %Schema{type: :string, example: "400"},
              code: %Schema{type: :string, example: "invalid_param"},
              title: %Schema{type: :string, example: "Invalid Parameter"},
              detail: %Schema{
                type: :string,
                example: "The start_date must be in ISO8601 format",
                nullable: true
              },
              source: %Schema{
                type: :object,
                nullable: true,
                properties: %{
                  pointer: %Schema{
                    type: :string,
                    example: "/data/attributes/start_date"
                  }
                }
              }
            }
          }
        }
      }
    })
  end

  defmodule Pagination do
    @moduledoc false
    require OpenApiSpex
    alias OpenApiSpex.Schema

    OpenApiSpex.schema(%{
      title: "Pagination",
      description: "Pagination metadata",
      type: :object,
      properties: %{
        has_more: %Schema{type: :boolean, example: true},
        next_cursor: %Schema{
          type: :string,
          nullable: true,
          example: "eyJpZCI6MTIzLCJjcmVhdGVkX2F0IjoiMjAyNS0wMS0wMVQwMDowMDowMFoifQ=="
        },
        total: %Schema{type: :integer, example: 150}
      }
    })
  end
end
