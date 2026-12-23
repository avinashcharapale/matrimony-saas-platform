# Production Architecture (Oracle Always Free ARM64)

## Target
- OCI VM.Standard.A1.Flex (Ampere ARM64), 2 OCPU / 12 GB RAM, Ubuntu 24.04 LTS
- Docker Compose, GHCR images (linux/arm64), immutable SHA tags
- Cost target: ?0 within Always Free (no paid cloud services)

## Diagram
```mermaid
flowchart TB
  Internet((Internet)) -->|80/443| Caddy[Caddy Reverse Proxy\nTLS + routing]

  subgraph VM[Oracle ARM64 VM - Docker]
    Caddy -->|admin.platform.com| SuperAdmin[web-super-admin\nnginx:8080]
    Caddy -->|tenant-domain /admin/*| TenantAdmin[web-tenant-admin\nnginx:8080\nbase /admin/]
    Caddy -->|tenant-domain /*| TenantUser[web-tenant-user\nnginx:8080]
    Caddy -->|/api /identity /tenant /profile /subscription /match /chat /notification /billing /gateway| Gateway[YARP Gateway\n:8080]

    Gateway --> Identity[Identity API]
    Gateway --> Tenant[Tenant API]
    Gateway --> Profile[Profile API]
    Gateway --> Subscription[Subscription API]
    Gateway --> Match[Match API]
    Gateway --> Chat[Chat API]
    Gateway --> Notification[Notification API]
    Gateway --> Billing[Billing API]

    Identity & Tenant & Profile & Subscription & Match & Chat & Notification & Billing & Gateway --> PG[(PostgreSQL 16\ninternal only)]
  end
```

## Networks
- `matrimony-edge`: Caddy + gateway + 3 web apps (only Caddy publishes 80/443)
- `matrimony-app` (internal): gateway <-> microservices
- `matrimony-data` (internal): services/gateway <-> postgres (no public port)

## Images (11 app images)
Backend (9): `app-gateway, app-identity, app-tenant, app-profile, app-subscription, app-match, app-chat, app-notification, app-billing`
Frontend (3): `app-tenant-user (web-angular), app-tenant-admin (admin-web), app-super-admin (super-admin)`
Infra: `postgres:16-alpine`, `caddy:2.8-alpine` (public images).

## Tenant / Domain Routing
- Super Admin: dedicated platform domain (`SUPER_ADMIN_DOMAIN`) -> super-admin app.
- Tenant custom domains (subdomains or independent domains): stored in PostgreSQL (`TenantDomains`), NOT hardcoded in Caddy.
- Same tenant domain serves both apps via path split:
  - `/admin/*` -> Tenant Admin Angular
  - `/*` -> Tenant User Angular
  - `/api|/identity|/tenant|/profile|/subscription|/match|/chat|/notification|/billing|/gateway/*` -> Gateway
- Tenant identity: gateway resolves by host (`ITenantResolver` -> Tenant service `/api/tenants-resolve`), forwards `X-Tenant-*`/claims; services also accept `X-Tenant-Id` / JWT tenant claim.
- New domain: add/verify in DB (TenantDomains) + DNS A record -> Caddy on-demand TLS asks gateway `/api/gateway/domain-allow` and provisions cert automatically. No image rebuild.

## RAM budget (12 GB target)
| Component | Limit |
|---|---:|
| PostgreSQL 16 | 1536 MB |
| Gateway | 384 MB |
| Identity | 384 MB |
| Tenant | 384 MB |
| Profile | 512 MB |
| Subscription | 320 MB |
| Match | 320 MB |
| Chat | 384 MB |
| Notification | 320 MB |
| Billing | 320 MB |
| 3x Angular/nginx | 192 MB (64 each) |
| Caddy | 128 MB |
| OS/Docker/headroom | ~4.8 GB |
| **Total container limits** | **~5.2 GB** (comfortable on 12 GB) |

Tune down if using 6GB shape.
