#!/usr/bin/env bash
set -euo pipefail

# Rollback to previous image tag recorded by deploy.sh.
# Usage: ./rollback.sh [--service <name>|all] [--tag <explicit-tag>]
# NEVER deletes Postgres volumes.

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
APP_DIR="${APP_DIR:-$(cd "$SCRIPT_DIR/.." && pwd)}"
STATE_DIR="$APP_DIR/.deploy"
MANIFEST="$STATE_DIR/current-images.env"
ENV_FILE="$APP_DIR/env/.env"

SERVICE="all"
TAG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --service) SERVICE="$2"; shift 2;;
    --tag) TAG="$2"; shift 2;;
    *) echo "Unknown arg: $1"; exit 2;;
  esac
done

[[ -f "$ENV_FILE" ]] || { echo "Missing $ENV_FILE"; exit 1; }
if [[ -z "$TAG" ]]; then
  [[ -f "$MANIFEST" ]] || { echo "No manifest found; pass --tag"; exit 1; }
  # previous tag: last PREVIOUS_IMAGE_TAG from deploy-history or env
  TAG=$(grep '^PREVIOUS_IMAGE_TAG=' "$STATE_DIR/deploy-history.log" 2>/dev/null | tail -1 | cut -d= -f2- || true)
  if [[ -z "$TAG" ]]; then
    TAG=$(grep '^IMAGE_TAG=' "$MANIFEST" | tail -1 | cut -d= -f2- || true)
  fi
fi
[[ -n "$TAG" ]] || { echo "No rollback tag found. Pass --tag explicitly."; exit 1; }

echo "==> Rolling back to tag=$TAG service=$SERVICE (no DB volume deletion)"
"$SCRIPT_DIR/deploy.sh" --tag "$TAG" --service "$SERVICE" --no-pull=false
echo "==> Rollback complete"
