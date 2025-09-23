#!/bin/bash

cd /Users/dev/Desktop/cash_flow_api

echo "=== コンパイル実行 ==="
mix compile 2>&1

if [ $? -eq 0 ]; then
    echo "✅ コンパイル成功"
    exit 0
else
    echo "❌ コンパイル失敗"
    exit 1
fi
