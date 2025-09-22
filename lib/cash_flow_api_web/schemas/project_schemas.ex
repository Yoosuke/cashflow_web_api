defmodule CashFlowApiWeb.Schemas.ProjectSchemas do
  @moduledoc """
  OpenAPI schemas for Project domain
  """
  alias CashFlowApiWeb.Schemas.CommonSchemas
  alias OpenApiSpex.Schema
  
  defmodule Project do
    @moduledoc false
    require OpenApiSpex
    
    OpenApiSpex.schema(%{
      title: "Project",
      type: :object,
      required: [:id, :name, :start_date],
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        name: %Schema{type: :string, example: "ECサイトリニューアル"},
        client: %Schema{type: :string, example: "株式会社ABC"},
        status: %Schema{
          type: :string,
          enum: ["active", "pending", "completed", "paused"],
          default: "pending"
        },
        contract_type: %Schema{
          type: :string,
          enum: ["fixed", "monthly", "hourly", "commission"]
        },
        monthly_revenue: %Schema{
          type: :string,
          description: "Monthly revenue as string to preserve decimal precision",
          example: "120000.00"
        },
        expected_duration: %Schema{
          type: :integer,
          description: "Expected duration in months",
          minimum: 0
        },
        start_date: %Schema{type: :string, format: :date},
        end_date: %Schema{type: :string, format: :date, nullable: true},
        description: %Schema{type: :string},
        risk_level: %Schema{
          type: :string,
          enum: ["low", "medium", "high"]
        },
        probability: %Schema{
          type: :integer,
          minimum: 0,
          maximum: 100
        },
        inserted_at: %Schema{type: :string, format: :"date-time"},
        updated_at: %Schema{type: :string, format: :"date-time"}
      }
    })
  end
  
  defmodule ProjectInput do
    @moduledoc false
    require OpenApiSpex
    
    OpenApiSpex.schema(%{
      title: "ProjectInput",
      type: :object,
      required: [:name, :start_date],
      properties: %{
        name: %Schema{type: :string, minLength: 1, maxLength: 255},
        client: %Schema{type: :string, maxLength: 255},
        status: %Schema{
          type: :string,
          enum: ["active", "pending", "completed", "paused"]
        },
        contract_type: %Schema{
          type: :string,
          enum: ["fixed", "monthly", "hourly", "commission"]
        },
        monthly_revenue: %Schema{type: :string},
        expected_duration: %Schema{type: :integer, minimum: 0},
        start_date: %Schema{type: :string, format: :date},
        end_date: %Schema{type: :string, format: :date},
        description: %Schema{type: :string},
        risk_level: %Schema{
          type: :string,
          enum: ["low", "medium", "high"]
        },
        probability: %Schema{type: :integer, minimum: 0, maximum: 100}
      }
    })
  end
  
  defmodule ProjectResponse do
    @moduledoc false
    require OpenApiSpex
    
    OpenApiSpex.schema(%{
      title: "ProjectResponse",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :object,
          required: [:id, :type, :attributes],
          properties: %{
            id: %Schema{type: :string},
            type: %Schema{type: :string, example: "project"},
            attributes: Project
          }
        }
      }
    })
  end
  
  defmodule ProjectListResponse do
    @moduledoc false
    require OpenApiSpex
    
    OpenApiSpex.schema(%{
      title: "ProjectListResponse",
      type: :object,
      required: [:data],
      properties: %{
        data: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            required: [:id, :type, :attributes],
            properties: %{
              id: %Schema{type: :string},
              type: %Schema{type: :string},
              attributes: Project
            }
          }
        },
        meta: CommonSchemas.Pagination
      }
    })
  end
end
