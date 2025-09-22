# Cash Flow API

キャッシュフロー管理システムのバックエンドAPI（Phoenix Framework）

## 🎯 概要

フロントエンド（React/TypeScript）で実装済みのキャッシュフロー管理UIを支えるREST APIサーバー。
Phoenix Frameworkを使用し、関数型プログラミングの原則に基づいて設計・実装。

## 🏗 アーキテクチャ

- **フレームワーク**: Phoenix Framework 1.7
- **言語**: Elixir 1.14+
- **データベース**: PostgreSQL 15
- **キャッシュ**: Redis
- **バックグラウンドジョブ**: Oban
- **API仕様**: OpenAPI 3.0

## 📦 主な機能

### Core Domains
- **Projects**: プロジェクト収益管理
- **Financing**: 資金調達管理
- **Expenses**: 経費管理
- **Tools**: ツールROI管理
- **Analytics**: 集計・シミュレーション
- **Accounting**: 会計基盤

### API Features
- JWT認証
- RBAC (Role-Based Access Control)
- ページネーション（Cursor/Offset）
- フィルタリング・ソート
- リアルタイムキャッシュ
- バックグラウンドジョブ処理

## 🚀 セットアップ

### 前提条件

- Elixir 1.14以上
- Erlang/OTP 25以上
- Docker & Docker Compose
- Make

### 初期セットアップ

```bash
# リポジトリのクローン
git clone https://github.com/your-org/cash-flow-api.git
cd cash-flow-api

# 環境変数の設定
cp .env.example .env
# .envファイルを編集して適切な値を設定

# Dockerコンテナの起動とセットアップ
make setup

# サーバーの起動
make server
```

## 🛠 開発

### よく使うコマンド

```bash
# サーバー起動
make server

# テスト実行
make test

# コード品質チェック
make quality

# マイグレーション実行
make db.migrate

# データベースリセット
make db.reset

# Dockerコンテナ管理
make docker-up    # 起動
make docker-down  # 停止
make docker-logs  # ログ表示
```

### プロジェクト構造

```
cash_flow_api/
├── config/           # 設定ファイル
├── lib/
│   ├── cash_flow/    # ビジネスロジック（コンテキスト）
│   │   ├── core/     # 共通モジュール
│   │   ├── projects/ # プロジェクトドメイン
│   │   ├── financing/# 資金調達ドメイン
│   │   ├── expenses/ # 経費ドメイン
│   │   ├── tools/    # ツールドメイン
│   │   ├── analytics/# 分析ドメイン
│   │   └── accounting/# 会計ドメイン
│   └── cash_flow_web/# Web層（コントローラー、ビュー等）
├── priv/
│   ├── repo/         # マイグレーション、シード
│   └── openapi/      # OpenAPI仕様
├── test/             # テスト
└── mix.exs           # プロジェクト定義
```

## 📋 API仕様

### エンドポイント例

```
GET    /api/v1/projects         # プロジェクト一覧
POST   /api/v1/projects         # プロジェクト作成
GET    /api/v1/projects/:id     # プロジェクト詳細
PUT    /api/v1/projects/:id     # プロジェクト更新
DELETE /api/v1/projects/:id     # プロジェクト削除

GET    /api/v1/analytics/cash_flow/summary  # キャッシュフロー集計
GET    /api/v1/analytics/kpis               # KPI取得
POST   /api/v1/analytics/simulations        # シミュレーション実行
```

詳細なAPI仕様は `/api/openapi` エンドポイントまたは `priv/openapi/openapi.yml` を参照。

## 🧪 テスト

```bash
# 全テスト実行
make test

# カバレッジ付きテスト
make test.coverage

# 単体テストのみ
make test.unit

# 統合テストのみ
make test.integration
```

## 📊 監視・観測性

- **メトリクス**: Telemetry + Prometheus
- **ログ**: 構造化JSON形式
- **トレーシング**: OpenTelemetry
- **ヘルスチェック**: `/api/health`

## 🔒 セキュリティ

- JWT Bearer認証
- RBAC（owner/admin/analyst/viewer）
- 入力バリデーション（Ecto.Changeset）
- SQLインジェクション対策
- CORS制御
- Rate Limiting（将来実装）

## 📝 コーディング規約

[コーディングルール](./docs/CODING_RULES.md) を参照。

主な原則：
- スキーマ先行・UI後追い
- 関数型・不変性重視
- DRY原則
- 小さく作る（1 PR = 1 目的）
- パイプ演算子での関数合成

## 🤝 コントリビューション

1. Issueを作成または既存のIssueを選択
2. ブランチを作成（`feature/<issue#>-<description>`）
3. 実装とテストを追加
4. `make quality` で品質チェック
5. PRを作成（テンプレートに従う）

## 📄 ライセンス

[MIT License](./LICENSE)

## 👥 チーム

- Backend Lead: @yoosukenakao
- Frontend Lead: [TBD]

## 📞 サポート

- Issue: [GitHub Issues](https://github.com/your-org/cash-flow-api/issues)
- Docs: [Wiki](https://github.com/your-org/cash-flow-api/wiki)
