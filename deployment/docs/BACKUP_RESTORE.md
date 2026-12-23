# Backup & Restore

## What to back up
- PostgreSQL database (`matrimony_saas`) ? contains tenants, domains, users, all service data.
- `/opt/matrimony/env/.env` ? secrets (store securely, not in git).
- Caddy data volume (`caddy_data`) ? ACME certs/account (optional; can be re-issued).

## Backup
```bash
cd /opt/matrimony
bash scripts/backup.sh /opt/matrimony/env/.env
# output: /opt/matrimony/backups/matrimony_<db>_<timestamp>.dump
```
Schedule via cron (example daily 2:30 AM UTC):
```bash
crontab -e
30 2 * * * cd /opt/matrimony && bash scripts/backup.sh >> /opt/matrimony/logs/backup.log 2>&1
```
Copy backups off-VM (OCI Object Storage free tier or local) ? do not rely only on VM disk.

## Restore
```bash
cd /opt/matrimony
bash scripts/restore.sh /opt/matrimony/backups/<file>.dump /opt/matrimony/env/.env
# prompts for RESTORE confirmation
```
Notes:
- Restores into existing DB (`--clean --if-exists`).
- Stop app services first for a clean restore: `docker compose ... stop gateway identity tenant profile subscription match chat notification billing`.
- Never run during uncertain state; take a fresh backup before restore.

## Postgres volume safety
- Deploy/rollback scripts NEVER run `docker compose down -v` and NEVER delete `postgres_data`.
- To migrate VM, copy backup dump + `.env`, recreate VM, restore dump.
