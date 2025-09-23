#!/bin/bash

cd /Users/dev/Desktop/cash_flow_api

echo "=== コンパイル実行 ==="
echo ""

# クリーンビルド
echo "1. キャッシュクリーニング..."
mix deps.compile --force 2>/dev/null

echo ""
echo "2. コンパイル実行..."
mix compile --force 2>&1

if [ $? -eq 0 ]; then
    echo ""
    echo "✅ コンパイル成功！"
    echo ""
    echo "3. サーバー起動可能です："
    echo "   iex -S mix phx.server"
    exit 0
else
    echo ""
    echo "❌ コンパイル失敗"
    echo "エラー内容を確認してください"
    exit 1
fi
