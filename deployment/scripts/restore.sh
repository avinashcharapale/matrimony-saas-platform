#!/usr/bin/env bash
set -euo pipefail

# Restore Postgres backup. DANGEROUS: overwrites data. Never run against unknown target.
# Usage: ./restore.sh <backup.dump> [/opt/matrimony/env/.env]

DUMP="${1:-}"
ENV_FILE="${2:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/env/.env}"
[[ -n "$DUMP" && -f "$DUMP" ]] || { echo "Usage: restore.sh <backup.dump> [env-file]"; exit 1; }
[[ -f "$ENV_FILE" ]] || { echo "Missing $ENV_FILE"; exit 1; }
set -a; source "$ENV_FILE"; set +a

echo "WARNING: This will restore into ${POSTGRES_DB:-matrimony_saas} on ${POSTGRES_HOST:-localhost}."
read -r -p "Type RESTORE to continue: " confirm
[[ "$confirm" == "RESTORE" ]] || { echo "Aborted"; exit 1; }

export PGPASSWORD="$POSTGRES_ADMIN_PASSWORD"
echo "==> Restoring $DUMP"
pg_restore -h "${POSTGRES_HOST:-localhost}" -p "${POSTGRES_PORT:-5432}" -U "${POSTGRES_ADMIN_USER:-postgres}" \
  -d "${POSTGRES_DB:-matrimony_saas}" --clean --if-exists --no-owner --no-privileges "$DUMP"
echo "==> Restore complete"
