# Domain Routing & Custom Domains

## Routing model
- **Super Admin**: `https://<SUPER_ADMIN_DOMAIN>` -> `web-super-admin:8080` (fixed platform domain).
- **Tenant domains** (subdomain or independent custom domain, stored in DB): same host serves two apps by path:
  - `https://tenant.example.com/` -> Tenant User app (`web-tenant-user`)
  - `https://tenant.example.com/admin/` -> Tenant Admin app (`web-tenant-admin`, built with baseHref `/admin/`)
  - `https://tenant.example.com/{api|identity|tenant|profile|subscription|match|chat|notification|billing|gateway|hubs}/...` -> YARP Gateway

This avoids relying on domain alone to distinguish tenant-admin vs tenant-user.

## Tenant resolution
- Frontend sends `x-tenant-host` (and `x-tenant-id` when known) via interceptor.
- Caddy forwards `X-Forwarded-Host`/`X-Tenant-Host` to gateway.
- Gateway resolves tenant by host via `GET /api/tenants-resolve` (Tenant service, DB-backed) and caches; it also exposes `GET /api/gateway/resolve?host=...`.
- `TenantResolutionMiddleware` resolves tenant from JWT `tenantId` claim or `X-Tenant-Id` header for authenticated calls.
- Tenant domains live in `Tenant` schema (`TenantDomain` table) with `Domain`, `IsPrimary`, `IsVerified`, `IsActive` (tenant). No Caddy hardcoding.

## Adding a new tenant custom domain (no rebuild/redeploy)
1. **DNS**: create `A` record for the domain (or subdomain) to the VM public IP. (For apex domains use A; `www` CNAME optional.)
2. **Register in platform**: create tenant / add domain via Tenant API/admin UI (TenantDomain row). Mark active/verified per your business rules.
3. **TLS**: Caddy has on-demand TLS (`on_demand_tls.ask = http://gateway:8080/api/gateway/domain-allow`).
   - When first HTTPS request arrives, Caddy asks gateway.
   - Gateway returns 200 only if domain is the configured super-admin/apex domain OR an active tenant domain in DB.
   - Caddy obtains/renews Let's Encrypt cert automatically. No wildcard cert required (and wildcard cannot cover independent apex domains).
4. **Verify**: `curl -I https://<domain>/health` (gateway path) and open site.

## DNS / TLS notes
- Ports 80 and 443 must be public. Port 80 is required for ACME HTTP-01 challenges.
- Do NOT use wildcard certs for independent customer domains; on-demand TLS handles them.
- If a domain is not in DB/active, cert issuance is denied (fail-closed).
- Rate/abuse: Caddy on_demand interval/burst limits issuance attempts; keep only real tenant domains active.

## Super Admin
- Use a single platform-controlled domain, e.g. `admin.platform.com`.
- Set `SUPER_ADMIN_DOMAIN` in env; Caddy serves super-admin SPA on that host only.
