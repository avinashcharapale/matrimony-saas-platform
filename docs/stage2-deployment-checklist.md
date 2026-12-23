> **SUPERSEDED (implemented):** see `deployment/` (compose, caddy, scripts, docs) and `.github/workflows/deploy-oracle.yml`. This checklist is retained for history.

# Stage 2 — Oracle ARM64 Deployment Checklist (planning only)

No Oracle VM has been provisioned. This document is a checklist for the future Stage 2 implementation; **no deployment workflow, VM script, production Compose file, or secret exists in this repository yet.**

## Prerequisites (before Stage 2 work starts)
- [ ] Oracle Cloud Always Free Ampere A1 ARM64 VM provisioned (Ubuntu 24.04 LTS arm64 recommended), static public IP reserved, SSH key secured.
- [ ] DNS records for the API/gateway host and the 3 Angular sites, plus TLS plan (Caddy or similar reverse proxy).
- [ ] Stage 1 verified on GitHub: all 12 `linux/arm64` images exist in GHCR with immutable `<source_sha>` tags; GHCR packages are private.
- [ ] GitHub App / PAT strategy decided for VM-side GHCR pull (read-only `packages: read` token, short-lived where possible).

## Host preparation (manual / future bootstrap)
- [ ] Install Docker Engine + Docker Compose plugin native `arm64` (no QEMU on the VM), enable and start `docker`.
- [ ] Create non-root deploy user with Docker group membership; lock down SSH (key-only, disable password auth, UFW allowing 22/80/443 only).
- [ ] Create `/opt/matrimony` directory owned by deploy user; place runtime `.env` with `chmod 600` (never commit secrets).
- [ ] Authenticate to `ghcr.io` on the VM (`docker login ghcr.io`) with a read-only token; verify `docker manifest inspect ghcr.io/avinashcharapale/app-gateway:<sha>` reports `linux/arm64`.

## Runtime configuration findings (from actual source)
- All 12 images listen on **8080**: 9 .NET services (`ASPNETCORE_URLS=http://+:8080`) and 3 Angular nginx-unprivileged images (`listen 8080`, SPA fallback, `/health` returns `ok`).
- `appsettings.json` in `MatrimonialSaaS.Gateway` defaults `ServiceUrls` / `ReverseProxy` destinations to `localhost:8001..8008` (Identity..Billing). On Compose networking these must be overridden (e.g. `ReverseProxy__Clusters__identity-cluster__Destinations__identity-api-1__Address=http://identity:8080` for all 8 clusters) or via a production appsettings mounted read-only.
- Gateway `appsettings.Production.json` currently contains placeholder `yourdomain.com` hostnames; Stage 2 must supply real endpoints and `Cors__AllowedOrigins` for the 3 sites.
- Services write Serilog rolling files to `../logs/<Service>/`; plan a writable volume or switch to console-only in production config.
- `DataMigrator` (`src/Tools/DataMigrator`) is a console tool, not an image: plan a one-shot migration step or job before first app start.
- PostgreSQL and any Redis/queue dependencies are external to these images; decide managed DB vs on-VM container and configure connection strings via environment variables.

## Deployment design decisions to confirm in Stage 2
- [ ] Single VM network (`docker network create matrimony`) with service DNS names: `gateway`, `identity`, `tenant`, `profile`, `subscription`, `match`, `chat`, `notification`, `billing`, plus `app-tenant-user`, `app-tenant-admin`, `app-super-admin`.
- [ ] Reverse proxy/TLS termination: map `https://<api-host>` -> `gateway:8080`, `https://<tenant-user-host>` -> `app-tenant-user:8080`, `https://<tenant-admin-host>` -> `app-tenant-admin:8080`, `https://<super-admin-host>` -> `app-super-admin:8080`.
- [ ] Deploy by **immutable SHA tag** (never `latest` as the production reference), recorded in a deployment manifest file on the host.
- [ ] Health checks (`/health`) for all 12 containers; restart policy `unless-stopped`; explicit memory limits suitable for 4GB Ampere A1 (4 OCPU / 24GB or 1 OCPU / 6GB Always Free shape depending on tier).
- [ ] Rollback = re-run Compose with the previously recorded SHA manifest (no destructive DB rollbacks).
- [ ] PostgreSQL backups and restoration test (separate from image deployment).

## Deliberately deferred (do not build yet)
- `deploy-oracle.yml` and any SSH/deployment automation.
- Production `docker-compose.yml` / `.env` / secrets.
- VM installation/bootstrap scripts, migrations runner, backup automation, rollback scripts.

## Expected usage reduction recap (Stage 1)
Only affected images rebuild on source pushes: single service ~1 build of 9 (≈89% fewer backend builds); single Angular app ~1 build of 3 (≈67% fewer web builds); full monorepo change still builds all 12. QEMU on `ubuntu-latest` can be replaced by setting `ARM64_RUNNER` to a native ARM64 runner later (paid/availability approval required).
