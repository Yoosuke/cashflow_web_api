#!/bin/bash

# Issue #6 実装確認スクリプト

echo "🔧 Issue #6: Projects Context 実装確認"
echo "========================================"

# 1. フォーマット
echo ""
echo "1. コードフォーマット実行..."
mix format lib/cash_flow_api/projects/*.ex test/cash_flow_api/projects/projects_test.exs

# 2. コンパイル
echo ""
echo "2. コンパイル実行..."
mix compile --warnings-as-errors

# 3. Credo
echo ""
echo "3. Credo静的解析..."
mix credo --strict lib/cash_flow_api/projects/

# 4. テスト実行
echo ""
echo "4. テスト実行..."
mix test test/cash_flow_api/projects/projects_test.exs

# 5. Dialyzer（型チェック）
echo ""
echo "5. 型チェック（簡易版）..."
mix dialyzer --no-check --halt-exit-status

echo ""
echo "✅ Issue #6 実装確認完了！"
