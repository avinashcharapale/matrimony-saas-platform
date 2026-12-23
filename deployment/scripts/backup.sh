#!/usr/bin/env bash
set -euo pipefail

# Backup Postgres database to a compressed dump. Does NOT touch volumes.
# Usage: ./backup.sh [/opt/matrimony/env/.env]

ENV_FILE="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/env/.env}"
[[ -f "$ENV_FILE" ]] || { echo "Missing $ENV_FILE"; exit 1; }
set -a; source "$ENV_FILE"; set +a

APP_DIR="${APP_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
BACKUP_DIR="$APP_DIR/backups"
mkdir -p "$BACKUP_DIR"
TS=$(date -u +%Y%m%dT%H%M%SZ)
FILE="$BACKUP_DIR/matrimony_${POSTGRES_DB:-matrimony_saas}_${TS}.dump"

echo "==> Backing up to $FILE"
export PGPASSWORD="$POSTGRES_ADMIN_PASSWORD"
pg_dump -h "${POSTGRES_HOST:-localhost}" -p "${POSTGRES_PORT:-5432}" -U "${POSTGRES_ADMIN_USER:-postgres}" \
  -d "${POSTGRES_DB:-matrimony_saas}" -Fc -Z 6 -f "$FILE"

ls -lh "$FILE"
echo "==> Backup complete"
echo "Restore: deployment/scripts/restore.sh $FILE"
