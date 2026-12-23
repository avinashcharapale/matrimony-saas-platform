# Troubleshooting

## Container not starting
```bash
cd /opt/matrimony
docker compose -f compose/docker-compose.yml -f compose/docker-compose.prod.yml --env-file env/.env ps
docker logs matrimony-gateway --tail=200
docker logs matrimony-identity --tail=200
```

## Image pull fails
- Check GHCR login: `docker login ghcr.io`
- Confirm image exists and is arm64: `docker manifest inspect ghcr.io/<owner>/app-gateway:<tag>`
- Confirm `GHCR_PULL_TOKEN` has `read:packages`.

## Wrong architecture
- Symptom: `exec format error`.
- Fix: ensure image was built with `platforms: linux/arm64` and VM is `aarch64` (`uname -m`).

## DB connection failures
- Ensure postgres is healthy: `docker exec matrimony-postgres pg_isready -U postgres -d matrimony_saas`
- Confirm `.env` DB user/password match Postgres init.
- Check services can resolve `postgres` on `matrimony-data` network.

## Migrations
- Ledger: `SELECT * FROM public.__deployment_migrations ORDER BY applied_at DESC;`
- Re-run safe: script skips applied filenames.
- For a failed migration, fix SQL, restore backup if needed, re-run.

## TLS / custom domain not working
- DNS A record must point to VM IP: `nslookup tenantdomain.com`
- Ports 80/443 open in OCI security list AND UFW.
- Check Caddy logs: `docker logs matrimony-caddy --tail=200`
- Confirm domain is active in DB (TenantDomains / tenant IsActive). The ask endpoint denies unknown domains.
- Test ask endpoint internally: `docker exec matrimony-caddy wget -qO- 'http://gateway:8080/api/gateway/domain-allow?domain=tenantdomain.com'`

## 502/504 from Caddy
- Upstream container unhealthy. Check `health-check.sh` and service logs.
- Gateway routing: ensure `ServiceUrlMode=Docker` and YARP cluster addresses use container names.

## Memory pressure (12GB VM)
- `docker stats --no-stream`
- Lower per-service limits in compose.prod.yml; keep Postgres `shared_buffers` conservative.
- Avoid adding monitoring stacks; use `docker logs` + `health-check.sh`.

## Rollback
```bash
bash scripts/rollback.sh --service all --tag <previous-sha>
```
Never deletes postgres volume.
