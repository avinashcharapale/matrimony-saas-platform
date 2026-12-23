#!/usr/bin/env bash
set -euo pipefail
# Applies SQL migrations in order to the production Postgres database.
# Usage: ./run-migrations.sh /opt/matrimony/env/.env

ENV_FILE="${1:-/opt/matrimony/env/.env}"
[[ -f "$ENV_FILE" ]] || { echo "Missing env file: $ENV_FILE"; exit 1; }
set -a; source "$ENV_FILE"; set +a

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
APP_DIR="${APP_DIR:-$(cd "$SCRIPT_DIR/.." && pwd)}"
MIGRATIONS_DIR="${MIGRATIONS_DIR:-$APP_DIR/migrations}"
# Default location when repo is copied to VM
if [[ ! -d "$MIGRATIONS_DIR" ]]; then
  MIGRATIONS_DIR="$APP_DIR/api/src/Shared/MatrimonialSaaS.Shared.Infrastructure/Migrations"
fi
[[ -d "$MIGRATIONS_DIR" ]] || { echo "Migrations dir not found: $MIGRATIONS_DIR"; exit 1; }

export PGPASSWORD="$POSTGRES_ADMIN_PASSWORD"
PSQL=(psql -h "${POSTGRES_HOST:-localhost}" -p "${POSTGRES_PORT:-5432}" -U "${POSTGRES_ADMIN_USER:-postgres}" -d "${POSTGRES_DB:-matrimony_saas}" -v ON_ERROR_STOP=1)

echo "==> Ensuring migration ledger table"
"${PSQL[@]}" <<'SQL'
CREATE TABLE IF NOT EXISTS public.__deployment_migrations (
  filename text PRIMARY KEY,
  applied_at timestamptz NOT NULL DEFAULT now()
);
SQL

echo "==> Applying migrations from $MIGRATIONS_DIR"
shopt -s nullglob
files=("$MIGRATIONS_DIR"/*.sql "$MIGRATIONS_DIR"/ProfileDbContext/*.sql)
IFS=$'\n' files=($(printf '%s\n' "${files[@]}" | sort)); unset IFS

for f in "${files[@]}"; do
  name=$(basename "$f")
  applied=$("${PSQL[@]}" -tAc "SELECT 1 FROM public.__deployment_migrations WHERE filename='${name}'" || true)
  if [[ "$applied" == "1" ]]; then
    echo "  skip $name"
    continue
  fi
  echo "  apply $name"
  "${PSQL[@]}" -f "$f"
  "${PSQL[@]}" -c "INSERT INTO public.__deployment_migrations(filename) VALUES ('${name}') ON CONFLICT DO NOTHING;"
done

echo "==> Migrations complete"
