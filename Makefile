.PHONY: help setup server test format check migrate seed reset docker-up docker-down docker-logs clean

# デフォルトターゲット
.DEFAULT_GOAL := help

# カラー出力
RED := \033[0;31m
GREEN := \033[0;32m
YELLOW := \033[0;33m
BLUE := \033[0;34m
NC := \033[0m # No Color

help: ## Show this help message
	@echo "${BLUE}Cash Flow API - Development Commands${NC}"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "${GREEN}%-20s${NC} %s\n", $$1, $$2}'

# ===== Setup Commands =====
setup: docker-up ## Initial project setup (Docker + Dependencies + DB)
	@echo "${YELLOW}Setting up Cash Flow API...${NC}"
	mix deps.get
	mix ecto.create
	mix ecto.migrate
	@echo "${GREEN}✓ Setup complete!${NC}"

install: ## Install dependencies
	mix deps.get
	mix deps.compile

# ===== Server Commands =====
server: ## Start Phoenix server with interactive shell
	iex -S mix phx.server

server.debug: ## Start Phoenix server in debug mode
	MIX_ENV=dev iex --erl "-kernel shell_history enabled" -S mix phx.server

# ===== Database Commands =====
db.create: ## Create database
	mix ecto.create

db.migrate: ## Run migrations
	mix ecto.migrate

db.rollback: ## Rollback last migration
	mix ecto.rollback

db.seed: ## Seed database with sample data
	mix run priv/repo/seeds.exs

db.reset: ## Reset database (drop, create, migrate, seed)
	mix ecto.drop
	mix ecto.create
	mix ecto.migrate
	mix run priv/repo/seeds.exs

db.setup: ## Setup database (create, migrate, seed)
	mix ecto.create
	mix ecto.migrate
	mix run priv/repo/seeds.exs

# ===== Test Commands =====
test: ## Run tests
	MIX_ENV=test mix test

test.watch: ## Run tests in watch mode
	MIX_ENV=test mix test.watch

test.coverage: ## Run tests with coverage report
	MIX_ENV=test mix test --cover

test.unit: ## Run unit tests only
	MIX_ENV=test mix test --only unit

test.integration: ## Run integration tests only
	MIX_ENV=test mix test --only integration

# ===== Code Quality Commands =====
format: ## Format code
	mix format

format.check: ## Check code formatting
	mix format --check-formatted

credo: ## Run Credo static analysis
	mix credo --strict

dialyzer: ## Run Dialyzer type checking
	mix dialyzer

quality: format.check credo dialyzer ## Run all code quality checks

lint: quality ## Alias for quality

# ===== Docker Commands =====
docker-up: ## Start Docker containers
	docker-compose up -d
	@echo "${GREEN}✓ Docker containers started${NC}"
	@echo "${BLUE}PostgreSQL: localhost:5432${NC}"
	@echo "${BLUE}Redis: localhost:6379${NC}"

docker-down: ## Stop Docker containers
	docker-compose down
	@echo "${YELLOW}Docker containers stopped${NC}"

docker-restart: docker-down docker-up ## Restart Docker containers

docker-logs: ## Show Docker logs
	docker-compose logs -f

docker-ps: ## Show Docker container status
	docker-compose ps

docker-clean: ## Remove Docker containers and volumes
	docker-compose down -v
	@echo "${RED}Docker containers and volumes removed${NC}"

# ===== Development Tools =====
console: ## Open IEx console with application
	iex -S mix

routes: ## Show all Phoenix routes
	mix phx.routes

docs: ## Generate documentation
	mix docs

release: ## Build release
	MIX_ENV=prod mix release

# ===== OpenAPI Commands =====
openapi.generate: ## Generate OpenAPI specification
	mix openapi.spec.json --spec CashFlowApiWeb.ApiSpec

openapi.validate: ## Validate OpenAPI specification
	@echo "${YELLOW}Validating OpenAPI spec...${NC}"
	# Add your OpenAPI validator command here

# ===== Git Commands =====
git.pre-commit: format quality test ## Run pre-commit checks

# ===== Cleanup Commands =====
clean: ## Clean build artifacts
	rm -rf _build
	rm -rf deps
	rm -rf .elixir_ls
	rm -rf cover
	rm -rf doc
	rm -rf logs
	rm -f *.dump
	@echo "${GREEN}✓ Cleaned build artifacts${NC}"

clean.all: clean docker-clean ## Clean everything (build + Docker)
	@echo "${GREEN}✓ All cleaned${NC}"

# ===== Utility Commands =====
env: ## Copy .env.example to .env
	cp -n .env.example .env 2>/dev/null || true
	@echo "${GREEN}✓ Environment file created (if not exists)${NC}"

logs.tail: ## Tail application logs
	tail -f logs/*.log

deps.tree: ## Show dependency tree
	mix deps.tree

deps.outdated: ## Check for outdated dependencies
	mix hex.outdated

# ===== Quick Commands =====
dev: docker-up server ## Start development environment (Docker + Server)

restart: ## Restart Phoenix server
	@echo "${YELLOW}Restarting Phoenix server...${NC}"
	@pkill -f "beam.*phx.server" || true
	@sleep 2
	@make server
