# Deployment Guide (Oracle ARM64)

## Prereqs
- VM provisioned (see ORACLE_VM_SETUP.md), DNS pointing to VM IP.
- GHCR images built by GitHub Actions (`build-images.yml`) for the target SHA.
- `deployment/env/.env` configured on VM.

## First deployment (VM)
```bash
ssh deploy@<VM_IP>
cd /opt/matrimony
# login to GHCR (once)
echo <GHCR_PULL_TOKEN> | docker login ghcr.io -u <GHCR_PULL_USER> --password-stdin

# deploy all (pulls images, validates ARM64, runs migrations, starts, health checks)
bash scripts/deploy.sh --tag <GIT_SHA_TAG> --service all --migrate
```

## Update a single service (no full restart)
```bash
# backend example
bash scripts/deploy.sh --tag <NEW_SHA> --service identity
# frontend example
bash scripts/deploy.sh --tag <NEW_SHA> --service web-tenant-admin
# gateway
bash scripts/deploy.sh --tag <NEW_SHA> --service gateway
```
Only the named service is pulled/recreated (`up -d --no-deps`); others keep running.

## Deploy from VS Code
- Use GitHub Actions extension or `gh` CLI:
```powershell
gh workflow run build-images.yml -f scope=images -f services=identity -f push=true
# after build completes, get SHA tag then:
gh workflow run deploy-oracle.yml -f image_tag=<sha> -f service=identity -f run_migrations=false
```
- Or SSH terminal in VS Code: run `deploy.sh` commands directly.

## Migrations
- SQL migrations live in `api/src/Shared/MatrimonialSaaS.Shared.Infrastructure/Migrations/*.sql` (and `ProfileDbContext/`).
- `run-migrations.sh` applies in filename order and records applied files in `public.__deployment_migrations` (idempotent).
- Run with `--migrate` during deploys that include schema changes. Safe to re-run.

## Rollback
```bash
bash scripts/rollback.sh --service identity
# or explicit tag
bash scripts/rollback.sh --service all --tag <PREVIOUS_SHA>
```
Rollback never deletes Postgres volumes.

## Health checks
```bash
bash scripts/health-check.sh all
docker compose -f compose/docker-compose.yml -f compose/docker-compose.prod.yml --env-file env/.env ps
```
