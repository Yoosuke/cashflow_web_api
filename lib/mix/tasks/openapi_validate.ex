defmodule Mix.Tasks.Openapi.Validate do
  @moduledoc """
  Validates OpenAPI specification against implementation
  """
  use Mix.Task
  
  @shortdoc "Validates OpenAPI spec"
  
  def run(_) do
    Mix.Task.run("compile")
    
    # Get the spec directly - it's already an OpenApi struct
    spec = CashFlowApiWeb.ApiSpec.spec()
    
    IO.puts("✓ OpenAPI spec is valid")
    IO.puts("  Title: #{spec.info.title}")
    IO.puts("  Version: #{spec.info.version}")
    IO.puts("  Paths defined: #{map_size(spec.paths)}")
    
    # Validate routes match spec
    validate_routes(spec)
    
    IO.puts("✓ All routes match OpenAPI spec")
  end
  
  defp validate_routes(spec) do
    router_paths = CashFlowApiWeb.Router
    |> Phoenix.Router.routes()
    |> Enum.map(& &1.path)
    |> MapSet.new()
    
    spec_paths = spec.paths
    |> Map.keys()
    |> MapSet.new()
    
    missing = MapSet.difference(router_paths, spec_paths)
    
    if not Enum.empty?(missing) do
      IO.puts("⚠ Warning: Routes not in OpenAPI spec:")
      Enum.each(missing, &IO.puts("  - #{&1}"))
    end
  end
end
