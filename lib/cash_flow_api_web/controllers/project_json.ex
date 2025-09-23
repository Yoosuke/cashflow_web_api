defmodule CashFlowApiWeb.ProjectJSON do
  @moduledoc """
  プロジェクトデータのJSON表現。
  
  APIレスポンスのためのシリアライザ。
  金額はDecimalを文字列に変換して精度を保持。
  """
  
  alias CashFlowApi.Core.Money
  alias CashFlowApi.Projects.Project
  
  @doc """
  プロジェクト一覧のJSON表現。
  """
  def index(%{projects: %{data: projects, meta: meta}}) do
    %{
      data: Enum.map(projects, &project_data/1),
      meta: meta_data(meta)
    }
  end
  
  @doc """
  単一プロジェクトのJSON表現。
  """
  def show(%{project: project}) do
    %{data: project_data(project)}
  end
  
  @doc """
  プロジェクト統計のJSON表現。
  """
  def statistics(%{statistics: stats}) do
    %{
      data: %{
        type: "project_statistics",
        attributes: %{
          total_projects: stats.total_projects,
          active_projects: stats.active_projects,
          total_expected_revenue: Money.to_string(stats.total_expected_revenue),
          average_duration: stats.average_duration,
          by_status: Map.new(stats.by_status, fn {k, v} ->
            {k, %{
              count: v.count,
              total_revenue: Money.to_string(v.total_revenue)
            }}
          end),
          by_risk_level: Map.new(stats.by_risk_level, fn {k, v} ->
            {k, %{
              count: v.count,
              average_probability: v.average_probability,
              total_revenue: Money.to_string(v.total_revenue),
              risk_adjusted_revenue: Money.to_string(v.risk_adjusted_revenue)
            }}
          end)
        }
      }
    }
  end
  
  @doc """
  エラーレスポンス。
  """
  def error(%{error: :not_found}) do
    %{
      errors: [
        %{
          status: "404",
          code: "not_found",
          title: "Project not found",
          detail: "The requested project could not be found"
        }
      ]
    }
  end
  
  def error(%{error: :forbidden}) do
    %{
      errors: [
        %{
          status: "403",
          code: "forbidden",
          title: "Access forbidden",
          detail: "You don't have permission to access this resource"
        }
      ]
    }
  end
  
  def error(%{changeset: %Ecto.Changeset{} = changeset}) do
    %{
      errors: translate_changeset_errors(changeset)
    }
  end
  
  def error(%{error: reason}) when is_atom(reason) or is_binary(reason) do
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
  
  # プライベートヘルパー関数
  
  defp project_data(%Project{} = project) do
    %{
      type: "project",
      id: project.id,
      attributes: %{
        name: project.name,
        client: project.client,
        status: project.status,
        contract_type: project.contract_type,
        monthly_revenue: Money.to_string(project.monthly_revenue),
        expected_duration: project.expected_duration,
        start_date: format_date(project.start_date),
        end_date: format_date(project.end_date),
        description: project.description,
        risk_level: project.risk_level,
        probability: project.probability,
        # 計算フィールド
        risk_adjusted_revenue: Money.to_string(Project.risk_adjusted_revenue(project)),
        total_expected_revenue: Money.to_string(Project.total_expected_revenue(project)),
        # タイムスタンプ
        created_at: format_datetime(project.inserted_at),
        updated_at: format_datetime(project.updated_at)
      },
      # 将来の関連データ用
      relationships: %{}
    }
  end
  
  defp meta_data(meta) do
    %{
      has_more: Map.get(meta, :has_more, false),
      next_cursor: Map.get(meta, :next_cursor),
      total_count: Map.get(meta, :total_count),
      page_size: Map.get(meta, :page_size)
    }
  end
  
  defp format_date(nil), do: nil
  defp format_date(%Date{} = date), do: Date.to_iso8601(date)
  defp format_date(date_string) when is_binary(date_string), do: date_string
  
  defp format_datetime(nil), do: nil
  defp format_datetime(%DateTime{} = datetime) do
    DateTime.to_iso8601(datetime)
  end
  defp format_datetime(%NaiveDateTime{} = datetime) do
    datetime
    |> DateTime.from_naive!("Etc/UTC")
    |> DateTime.to_iso8601()
  end
  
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
  defp humanize_error(error) when is_binary(error), do: error
end
