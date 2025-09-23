#!/bin/bash

# Issue #10 Tools ドメイン実装の動作確認

echo "======================================="
echo "Issue #10: Tools Domain Implementation"
echo "======================================="
echo ""

# 1. データベースのセットアップと確認
echo "1. データベースの準備..."
echo "---"
mix ecto.migrate

echo ""
echo "2. コンパイルチェック..."
echo "---"
mix compile --warnings-as-errors

echo ""
echo "3. テスト実行..."
echo "---"
mix test test/cash_flow_api/tools/tool_test.exs
mix test test/cash_flow_api/tools/tools_test.exs

echo ""
echo "4. API動作確認用データの作成..."
echo "---"
cat << 'EOF' | mix run -
alias CashFlow.Tools

# サンプルツールの作成
tools = [
  %{
    name: "GitHub Enterprise",
    category: "Development",
    monthly_cost: "15000",
    time_saved: 30,
    revenue_contribution: "50000",
    description: "Source code management and collaboration platform",
    status: "active",
    vendor: "GitHub Inc."
  },
  %{
    name: "Slack",
    category: "Communication",
    monthly_cost: "5000",
    time_saved: 20,
    revenue_contribution: "10000",
    description: "Team communication and collaboration",
    status: "active",
    vendor: "Slack Technologies"
  },
  %{
    name: "Jira",
    category: "Project Management",
    monthly_cost: "8000",
    time_saved: 15,
    revenue_contribution: "25000",
    description: "Issue tracking and project management",
    status: "active",
    vendor: "Atlassian"
  },
  %{
    name: "AWS",
    category: "Infrastructure",
    monthly_cost: "50000",
    time_saved: 100,
    revenue_contribution: "200000",
    description: "Cloud infrastructure services",
    status: "active",
    vendor: "Amazon"
  }
]

Enum.each(tools, fn tool_attrs ->
  case Tools.create_tool(tool_attrs) do
    {:ok, tool} -> IO.puts("Created tool: #{tool.name}")
    {:error, changeset} -> IO.puts("Failed to create tool: #{inspect(changeset.errors)}")
  end
end)

IO.puts("\nTools created successfully!")
EOF

echo ""
echo "======================================="
echo "実装完了サマリー"
echo "======================================="
echo "✅ Toolsテーブルのマイグレーション作成"
echo "✅ Tool スキーマ (lib/cash_flow/tools/tool.ex)"
echo "✅ Tools コンテキスト (lib/cash_flow/tools/tools.ex)"
echo "✅ ToolQuery モジュール (lib/cash_flow/tools/tool_query.ex)"
echo "✅ ROICalculation モジュール (lib/cash_flow/tools/roi_calculation.ex)"
echo "✅ ToolController 実装"
echo "✅ ToolJSON ビュー"
echo "✅ ルーティング設定"
echo "✅ テストファイル作成"
echo ""
echo "利用可能なエンドポイント:"
echo "- GET    /api/v1/tools              - ツール一覧"
echo "- GET    /api/v1/tools/:id          - ツール詳細"
echo "- POST   /api/v1/tools              - ツール作成"
echo "- PUT    /api/v1/tools/:id          - ツール更新"
echo "- DELETE /api/v1/tools/:id          - ツール削除"
echo "- GET    /api/v1/tools/stats/by_category    - カテゴリ別集計"
echo "- GET    /api/v1/tools/stats/total_cost     - コスト合計"
echo "- GET    /api/v1/tools/:id/roi              - ROI計算"
echo "- POST   /api/v1/tools/roi/batch            - 複数ROI計算"
echo ""
