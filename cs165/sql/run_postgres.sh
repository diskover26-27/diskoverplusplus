#!/usr/bin/env bash
# =============================================================================
# Run all CS 165 SQL scripts against the local Docker PostgreSQL 16 container
# (container: diskover-postgres, defined in docker-compose.yml).
# Usage:
#   bash cs165/sql/run_postgres.sh
# =============================================================================
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SQL_DIR="$ROOT/cs165/sql"
DB_NAME="${DB_NAME:-diskover}"
DB_USER="${DB_USER:-postgres}"

echo ">> 1/4 Creating normalized schema (diskover_cs165)..."
docker compose -f "$ROOT/docker-compose.yml" exec -T db \
  psql -v ON_ERROR_STOP=1 -U "$DB_USER" -d "$DB_NAME" < "$SQL_DIR/01_schema_ddl.sql"

echo ">> 2/4 Loading curated UP Diliman sample dataset..."
docker compose -f "$ROOT/docker-compose.yml" exec -T db \
  psql -v ON_ERROR_STOP=1 -U "$DB_USER" -d "$DB_NAME" < "$SQL_DIR/02_sample_data.sql"

echo ">> 3/4 Running analytical queries on baseline seeded dataset..."
docker compose -f "$ROOT/docker-compose.yml" exec -T db \
  psql -v ON_ERROR_STOP=1 -U "$DB_USER" -d "$DB_NAME" < "$SQL_DIR/04_analytical_queries.sql"

echo ">> 4/4 Running ACID transaction demonstrations (INSERT/UPDATE/DELETE/ROLLBACK)..."
docker compose -f "$ROOT/docker-compose.yml" exec -T db \
  psql -v ON_ERROR_STOP=1 -U "$DB_USER" -d "$DB_NAME" < "$SQL_DIR/03_transactions.sql"

echo ">> All CS 165 SQL scripts completed successfully!"
