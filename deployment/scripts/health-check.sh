#!/usr/bin/env bash
set -euo pipefail

# Usage: ./health-check.sh [service|all]
SERVICE="${1:-all}"
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
APP_DIR="${APP_DIR:-$(cd "$SCRIPT_DIR/.." && pwd)}"
COMPOSE_BASE="$APP_DIR/compose/docker-compose.yml"
COMPOSE_PROD="$APP_DIR/compose/docker-compose.prod.yml"
ENV_FILE="$APP_DIR/env/.env"
[[ -f "$ENV_FILE" ]] || { echo "Missing $ENV_FILE"; exit 1; }

compose() { docker compose -f "$COMPOSE_BASE" -f "$COMPOSE_PROD" --env-file "$ENV_FILE" "$@"; }

check_container() {
  local name="$1"
  local cid status health
  cid=$(compose ps -q "$name" 2>/dev/null || true)
  if [[ -z "$cid" ]]; then echo "FAIL $name (not running)"; return 1; fi
  status=$(docker inspect -f '{{.State.Status}}' "$cid" 2>/dev/null || true)
  health=$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$cid" 2>/dev/null || true)
  if [[ "$status" != "running" ]]; then echo "FAIL $name status=$status health=$health"; return 1; fi
  if [[ "$health" == "unhealthy" ]]; then echo "FAIL $name health=unhealthy"; return 1; fi
  echo "OK   $name status=$status health=$health"
}

check_url() {
  local name="$1" url="$2"
  if curl -fsS --max-time 5 "$url" >/dev/null; then echo "OK   $name $url"; else echo "FAIL $name $url"; return 1; fi
}

FAIL=0
if [[ "$SERVICE" == "all" ]]; then
  for svc in postgres gateway identity tenant profile subscription match chat notification billing web-tenant-user web-tenant-admin web-super-admin caddy; do
    check_container "$svc" || FAIL=1
  done
  # internal endpoint checks via docker exec
  for svc in gateway identity tenant profile subscription match chat notification billing; do
    cid=$(compose ps -q "$svc" 2>/dev/null || true)
    if [[ -n "$cid" ]]; then
      if docker exec "$cid" sh -c "curl -fsS http://localhost:8080/health >/dev/null 2>&1 || wget -q -O /dev/null http://localhost:8080/health" >/dev/null 2>&1; then
        echo "OK   $svc /health"
      else
        echo "WARN $svc /health not reachable inside container (may still be starting)"
      fi
    fi
  done
else
  check_container "$SERVICE" || FAIL=1
fi

if [[ "$FAIL" -ne 0 ]]; then
  echo "Health check: FAILED"
  exit 1
fi
echo "Health check: PASSED"
