#!/usr/bin/env bash
set -euo pipefail

# Deploy/update Matrimony SaaS on Oracle ARM64 VM.
# Usage:
#   ./deploy.sh --tag <sha-or-tag> [--service <name>|all] [--migrate] [--no-pull]
# Services: gateway identity tenant profile subscription match chat notification billing web-tenant-user web-tenant-admin web-super-admin caddy all

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
APP_DIR="${APP_DIR:-$(cd "$SCRIPT_DIR/.." && pwd)}"
COMPOSE_BASE="$APP_DIR/compose/docker-compose.yml"
COMPOSE_PROD="$APP_DIR/compose/docker-compose.prod.yml"
ENV_FILE="$APP_DIR/env/.env"
STATE_DIR="$APP_DIR/.deploy"
MANIFEST="$STATE_DIR/current-images.env"

TAG=""
SERVICE="all"
RUN_MIGRATE="false"
PULL="true"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --tag) TAG="$2"; shift 2;;
    --service) SERVICE="$2"; shift 2;;
    --migrate) RUN_MIGRATE="true"; shift;;
    --no-pull) PULL="false"; shift;;
    *) echo "Unknown arg: $1"; exit 2;;
  esac
done

[[ -f "$ENV_FILE" ]] || { echo "Missing $ENV_FILE. Copy deployment/env/.env.example"; exit 1; }
[[ -n "$TAG" ]] || { echo "--tag <image-tag> required (immutable SHA recommended)"; exit 2; }

mkdir -p "$STATE_DIR" "$APP_DIR/backups"
set -a; source "$ENV_FILE"; set +a
export IMAGE_TAG="$TAG"

compose() {
  docker compose -f "$COMPOSE_BASE" -f "$COMPOSE_PROD" --env-file "$ENV_FILE" "$@"
}

map_service() {
  case "$1" in
    gateway|identity|tenant|profile|subscription|match|chat|notification|billing|postgres|caddy) echo "$1";;
    web-tenant-user|tenant-user|web-angular) echo "web-tenant-user";;
    web-tenant-admin|tenant-admin|admin-web) echo "web-tenant-admin";;
    web-super-admin|super-admin) echo "web-super-admin";;
    all) echo "all";;
    *) echo ""; return 1;;
  esac
}

TARGET=$(map_service "$SERVICE") || { echo "Unknown service '$SERVICE'"; exit 2; }

echo "==> Deploy tag=$TAG service=$TARGET migrate=$RUN_MIGRATE"
echo "==> Preflight"
docker version >/dev/null
docker compose version >/dev/null
ARCH=$(uname -m)
[[ "$ARCH" == "aarch64" || "$ARCH" == "arm64" ]] || echo "WARN: host arch is $ARCH (expected arm64)"

echo "==> Validate compose config"
compose config -q

pull_one() {
  local svc="$1"
  local img
  img=$(compose config --images | grep "/app-" | grep -E "/app-${svc#web-}:" || true)
  if [[ -z "$img" ]]; then
    img=$(compose images -q "$svc" 2>/dev/null || true)
  fi
}

if [[ "$PULL" == "true" ]]; then
  echo "==> Pull images"
  if [[ "$TARGET" == "all" ]]; then
    compose pull
  else
    compose pull "$TARGET"
  fi
fi

echo "==> Verify ARM64 image manifests (selected)"
verify_image() {
  local svc="$1"
  local image
  image="ghcr.io/${GHCR_OWNER}/app-${svc}:${TAG}"
  case "$svc" in
    web-tenant-user) image="ghcr.io/${GHCR_OWNER}/app-tenant-user:${TAG}";;
    web-tenant-admin) image="ghcr.io/${GHCR_OWNER}/app-tenant-admin:${TAG}";;
    web-super-admin) image="ghcr.io/${GHCR_OWNER}/app-super-admin:${TAG}";;
    gateway|identity|tenant|profile|subscription|match|chat|notification|billing) image="ghcr.io/${GHCR_OWNER}/app-${svc}:${TAG}";;
    *) return 0;;
  esac
  echo "  - $image"
  if docker manifest inspect "$image" >/dev/null 2>&1; then
    docker manifest inspect "$image" | jq -e '.manifests[]?.platform.architecture=="arm64" or .platform.architecture=="arm64"' >/dev/null \
      || { echo "ERROR: $image is not linux/arm64"; exit 1; }
  else
    # local image inspect fallback
    docker image inspect "$image" --format '{{.Architecture}}' 2>/dev/null | grep -q arm64 \
      || echo "  (manifest inspect unavailable locally; ensure image was built for arm64)"
  fi
}

if [[ "$TARGET" == "all" ]]; then
  for s in gateway identity tenant profile subscription match chat notification billing web-tenant-user web-tenant-admin web-super-admin; do verify_image "$s"; done
else
  verify_image "$TARGET"
fi

if [[ "$RUN_MIGRATE" == "true" ]]; then
  echo "==> Run database migrations (SQL files in order)"
  "$SCRIPT_DIR/run-migrations.sh" "$ENV_FILE"
fi

echo "==> Start/update containers (no volume deletion)"
if [[ "$TARGET" == "all" ]]; then
  compose up -d --remove-orphans
else
  compose up -d --no-deps "$TARGET"
fi

echo "==> Health check"
"$SCRIPT_DIR/health-check.sh" "$TARGET" || { echo "Health check failed"; exit 1; }

echo "==> Record manifest"
{
  echo "DEPLOYED_AT=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "IMAGE_TAG=$TAG"
  echo "SERVICE=$TARGET"
  echo "PREVIOUS_IMAGE_TAG=${PREVIOUS_IMAGE_TAG:-}"
} >> "$STATE_DIR/deploy-history.log"
if [[ -f "$MANIFEST" ]]; then
  prev=$(grep '^IMAGE_TAG=' "$MANIFEST" | tail -1 | cut -d= -f2- || true)
  sed -i "s/^PREVIOUS_IMAGE_TAG=.*/PREVIOUS_IMAGE_TAG=${prev}/" "$ENV_FILE" 2>/dev/null || true
fi
cat > "$MANIFEST" <<EOF
IMAGE_TAG=$TAG
DEPLOYED_AT=$(date -u +%Y-%m-%dT%H:%M:%SZ)
SERVICE=$TARGET
EOF

echo "==> Deployment complete: $TAG ($TARGET)"
