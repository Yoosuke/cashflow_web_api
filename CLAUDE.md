# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**Cash Flow API** - REST API backend for a cash flow management system built with Phoenix Framework 1.7 and Elixir 1.14+.

## Key Commands

### Development
```bash
# Initial setup (Docker + Dependencies + DB)
make setup

# Start Phoenix server
make server

# Run tests
make test

# Run specific test file
mix test test/cash_flow_api/core/repo_test.exs

# Run tests with specific tag
mix test --only unit
mix test --only integration

# Code quality checks (format, credo, dialyzer)
make quality

# Database operations
make db.migrate      # Run migrations
make db.rollback     # Rollback last migration
make db.reset        # Drop, create, migrate, seed
make db.seed         # Seed with sample data

# Docker management
make docker-up       # Start PostgreSQL and Redis
make docker-down     # Stop containers
make docker-logs     # View container logs

# Generate JWT tokens for testing
mix token.generate --role admin
mix token.generate --all-roles
```

## Architecture

### Domain-Driven Design Structure
```
lib/
├── cash_flow_api/           # Business logic (contexts)
│   ├── core/               # Shared business logic modules
│   │   ├── repo.ex         # Database operations with error handling
│   │   ├── filtering.ex    # Dynamic query filtering
│   │   ├── sort.ex         # Sort parsing and application
│   │   ├── pagination.ex   # Cursor/offset pagination
│   │   └── money.ex        # Decimal-based money handling
│   ├── auth/               # Authentication & authorization
│   │   ├── token.ex        # JWT management (access: 1h, refresh: 30d)
│   │   └── policy.ex       # RBAC (owner > admin > analyst > viewer)
│   └── projects/           # Domain modules (projects, financing, expenses, etc.)
└── cash_flow_api_web/       # Web layer
    ├── controllers/         # REST API controllers
    ├── plugs/              # Phoenix middleware
    └── schemas/            # OpenAPI schemas
```

### Key Design Principles

1. **Schema-First, UI-Later**: Define API contracts (OpenAPI) before implementation
2. **Functional Programming**: Pure functions, immutable data, pipe operators
3. **Error Handling**: Always return tuples `{:ok, result}` or `{:error, reason}`
4. **Use `with` for error chains**: Handle multiple operations that might fail

## Coding Conventions

### Error Handling Pattern
```elixir
def create_project(attrs) do
  with {:ok, project} <- Project.changeset(%Project{}, attrs) |> Repo.insert(),
       {:ok, _} <- ProjectLog.log_creation(project) do
    {:ok, project}
  else
    {:error, changeset} -> {:error, changeset}
    {:error, reason} -> {:error, reason}
  end
end
```

### Money Handling
- Always use `Decimal` type for money values
- Return as strings in API responses
- Use `Core.Money` module for formatting

### Database Conventions
- Primary keys: UUID v7
- Timestamps: Always UTC, displayed as Asia/Tokyo
- Soft deletes: Use `deleted_at` field
- Transactions: Use `Core.Repo.transaction/1`

### Performance Requirements
- List endpoints: p95 < 200ms for 50 items
- Use pagination for large datasets
- Leverage Redis caching via Cachex

### Security
- Never use `String.to_atom/1` (prevents atom exhaustion)
- JWT authentication required for all endpoints
- Role-based access control enforced
- Input validation via Ecto.Changeset

## Testing

### Coverage Requirements
- Core modules: 90%+
- Auth modules: 85%+
- Domain modules: 85%+

### Test Organization
```
test/
├── cash_flow_api/        # Business logic tests
│   ├── core/            # Core module tests
│   └── [domain]/        # Domain-specific tests
├── cash_flow_api_web/   # Controller tests
└── support/             # Test helpers (factories, mocks)
```

### Running Tests
```bash
# All tests
make test

# With coverage
make test.coverage

# Specific file
mix test test/path/to/test.exs

# Specific line
mix test test/path/to/test.exs:42
```

## Common Patterns

### Filtering with Core.Filtering
```elixir
query = Core.Filtering.apply_filters(Project, filters, [
  :name,           # Simple equality
  :status,         # Enum field
  {:amount, :gte}, # Range filter
  :created_at      # Date filtering
])
```

### Pagination
```elixir
# Cursor-based
{:ok, %{data: projects, meta: meta}} = 
  Core.Pagination.paginate_cursor(query, params)

# Offset-based
{:ok, %{data: projects, meta: meta}} = 
  Core.Pagination.paginate_offset(query, params)
```

### Authorization
```elixir
with :ok <- Policy.authorize(:project_create, user) do
  # Authorized action
else
  {:error, :forbidden} -> {:error, :forbidden}
end
```

## Environment Configuration

- Development DB: PostgreSQL on port 5432
- Test DB: PostgreSQL on port 5434
- Redis: Port 6379
- API runs on: http://localhost:4000

## Important Notes

1. Always check existing modules in `lib/cash_flow_api/core/` before creating utilities
2. Use existing error handling patterns from `Core.Repo`
3. Follow the established tuple return convention
4. All new code must have tests
5. Run `make quality` before committing

## Tool Usage Guidelines

- **Claude Code**: Use for regular implementation tasks, code navigation, and typical refactoring.  
- **Codex CLI**:  
  - Use for bug analysis when a fix attempt has failed more than twice.  
  - Use for discussing or validating high-level architecture design.  
