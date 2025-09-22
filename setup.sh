#!/bin/bash

# カラー出力
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== Cash Flow API セットアップ ===${NC}"

# 1. 環境変数ファイルの作成
if [ ! -f .env ]; then
  echo -e "${YELLOW}環境変数ファイルを作成中...${NC}"
  cp .env.example .env
  echo -e "${GREEN}✓ .env ファイルを作成しました${NC}"
else
  echo -e "${GREEN}✓ .env ファイルは既に存在します${NC}"
fi

# 2. 依存関係のインストール
echo -e "${YELLOW}依存関係をインストール中...${NC}"
mix deps.get
if [ $? -eq 0 ]; then
  echo -e "${GREEN}✓ 依存関係のインストール完了${NC}"
else
  echo -e "${RED}✗ 依存関係のインストールに失敗しました${NC}"
  exit 1
fi

# 3. 依存関係のコンパイル
echo -e "${YELLOW}依存関係をコンパイル中...${NC}"
mix deps.compile
if [ $? -eq 0 ]; then
  echo -e "${GREEN}✓ 依存関係のコンパイル完了${NC}"
else
  echo -e "${RED}✗ 依存関係のコンパイルに失敗しました${NC}"
  exit 1
fi

# 4. 必要なディレクトリの作成
echo -e "${YELLOW}必要なディレクトリを作成中...${NC}"
mkdir -p priv/repo/migrations
echo -e "${GREEN}✓ ディレクトリの作成完了${NC}"

# 5. データベースの作成
echo -e "${YELLOW}データベースを作成中...${NC}"
mix ecto.create
if [ $? -eq 0 ]; then
  echo -e "${GREEN}✓ データベースの作成完了${NC}"
else
  echo -e "${YELLOW}! データベースは既に存在するか、作成に失敗しました${NC}"
fi

# 6. マイグレーションの実行
echo -e "${YELLOW}マイグレーションを実行中...${NC}"
mix ecto.migrate
if [ $? -eq 0 ]; then
  echo -e "${GREEN}✓ マイグレーション完了${NC}"
else
  echo -e "${YELLOW}! マイグレーションがないか、実行済みです${NC}"
fi

echo -e "${GREEN}=== セットアップ完了！ ===${NC}"
echo -e "${BLUE}サーバーを起動するには以下のコマンドを実行してください:${NC}"
echo -e "${YELLOW}  mix phx.server${NC}"
echo -e "または"
echo -e "${YELLOW}  make server${NC}"
