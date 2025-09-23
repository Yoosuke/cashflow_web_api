defmodule CashFlow.ToolsTest do
  @moduledoc false
  use CashFlow.DataCase
  alias CashFlow.Tools

  describe "Tools context" do
    def tool_fixture(attrs \\ %{}) do
      default_attrs = %{
        name: "Test Tool",
        category: "Development",
        monthly_cost: "5000",
        time_saved: 10,
        revenue_contribution: "20000",
        description: "Test tool description",
        status: "active",
        vendor: "Test Vendor"
      }
      
      {:ok, tool} = Tools.create_tool(Map.merge(default_attrs, attrs))
      tool
    end

    test "list_tools/1 returns all tools" do
      tool1 = tool_fixture(%{name: "Tool 1"})
      tool_fixture(%{name: "Tool 2"})
      
      {:ok, result} = Tools.list_tools()
      assert length(result.entries) == 2
      assert Enum.any?(result.entries, &(&1.id == tool1.id))
    end

    test "list_tools/1 with filters" do
      tool_fixture(%{name: "Active Tool", status: "active"})
      tool_fixture(%{name: "Trial Tool", status: "trial"})
      
      {:ok, result} = Tools.list_tools(filters: %{status: "active"})
      assert length(result.entries) == 1
      assert hd(result.entries).status == :active
    end

    test "list_tools/1 with pagination" do
      for i <- 1..5, do: tool_fixture(%{name: "Tool #{i}"})
      
      {:ok, result} = Tools.list_tools(page: %{size: 2})
      assert length(result.entries) == 2
      assert result.meta.has_more == true
    end

    test "get_tool/1 returns the tool with given id" do
      tool = tool_fixture()
      {:ok, fetched_tool} = Tools.get_tool(tool.id)
      assert fetched_tool.id == tool.id
    end

    test "get_tool/1 returns error for invalid id" do
      assert {:error, :not_found} = Tools.get_tool(Ecto.UUID.generate())
    end

    test "create_tool/1 with valid data creates a tool" do
      attrs = %{
        name: "New Tool",
        monthly_cost: "3000",
        category: "Analytics",
        time_saved: 5
      }
      
      assert {:ok, tool} = Tools.create_tool(attrs)
      assert tool.name == "New Tool"
      assert Decimal.equal?(tool.monthly_cost, Decimal.new("3000"))
      assert tool.time_saved == 5
    end

    test "create_tool/1 with invalid data returns error changeset" do
      assert {:error, changeset} = Tools.create_tool(%{})
      refute changeset.valid?
    end

    test "update_tool/2 with valid data updates the tool" do
      tool = tool_fixture()
      update_attrs = %{name: "Updated Tool", monthly_cost: "7500"}
      
      assert {:ok, updated_tool} = Tools.update_tool(tool, update_attrs)
      assert updated_tool.name == "Updated Tool"
      assert Decimal.equal?(updated_tool.monthly_cost, Decimal.new("7500"))
    end

    test "delete_tool/1 deletes the tool" do
      tool = tool_fixture()
      assert {:ok, _} = Tools.delete_tool(tool)
      assert {:error, :not_found} = Tools.get_tool(tool.id)
    end

    test "calculate_roi/2 calculates ROI for a tool" do
      tool = tool_fixture(%{
        monthly_cost: "5000",
        time_saved: 10,
        revenue_contribution: "20000"
      })
      
      {:ok, roi_data} = Tools.calculate_roi(tool, hourly_rate: Decimal.new("3000"))
      
      assert roi_data.tool_id == tool.id
      assert roi_data.monthly_cost == "5000"
      # 10 hours * 3000 = 30000 + 20000 revenue = 50000 benefit
      # ROI = (50000 - 5000) / 5000 * 100 = 900%
      assert roi_data.roi_percentage == "900.00"
    end

    test "tools_by_category/0 returns grouped stats" do
      tool_fixture(%{category: "Development", monthly_cost: "5000"})
      tool_fixture(%{category: "Development", monthly_cost: "3000"})
      tool_fixture(%{category: "Analytics", monthly_cost: "7000"})
      
      {:ok, stats} = Tools.tools_by_category()
      
      dev_stats = Enum.find(stats, &(&1.category == "Development"))
      assert dev_stats.count == 2
      assert Decimal.equal?(dev_stats.total_monthly_cost, Decimal.new("8000"))
      
      analytics_stats = Enum.find(stats, &(&1.category == "Analytics"))
      assert analytics_stats.count == 1
      assert Decimal.equal?(analytics_stats.total_monthly_cost, Decimal.new("7000"))
    end

    test "total_monthly_cost/1 returns sum of active tools" do
      tool_fixture(%{status: "active", monthly_cost: "5000"})
      tool_fixture(%{status: "active", monthly_cost: "3000"})
      tool_fixture(%{status: "cancelled", monthly_cost: "2000"})
      
      {:ok, total} = Tools.total_monthly_cost()
      assert Decimal.equal?(total, Decimal.new("8000"))
    end

    test "total_time_saved/1 returns sum of time saved" do
      tool_fixture(%{status: "active", time_saved: 10})
      tool_fixture(%{status: "active", time_saved: 15})
      tool_fixture(%{status: "cancelled", time_saved: 5})
      
      {:ok, total} = Tools.total_time_saved()
      assert total == 25  # active tools only
    end
  end
end
