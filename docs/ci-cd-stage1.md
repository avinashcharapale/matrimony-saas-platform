# Stage 1 CI/CD — Selective GHCR Image Builds (ARM64)

Scope: build and publish 12 `linux/arm64` images to GitHub Container Registry. No Oracle VM provisioning or deployment automation.

## Image catalog (12)

| Image (`ghcr.io/avinashcharapale/...`) | Source repo | Build arg | Dockerfile | Context |
|---|---|---|---|---|
| `app-gateway` | `matrimony-saas-api` | `SERVICE=Gateway/MatrimonialSaaS.Gateway` | `Dockerfile` | `.` (api at `api/`) |
| `app-billing` | `matrimony-saas-api` | `SERVICE=Services/Billing/MatrimonialSaaS.Services.Billing.API` | `Dockerfile` | `.` |
| `app-chat` | `matrimony-saas-api` | `SERVICE=Services/Chat/MatrimonialSaaS.Services.Chat.API` | `Dockerfile` | `.` |
| `app-identity` | `matrimony-saas-api` | `SERVICE=Services/Identity/MatrimonialSaaS.Services.Identity.API` | `Dockerfile` | `.` |
| `app-match` | `matrimony-saas-api` | `SERVICE=Services/Match/MatrimonialSaaS.Services.Match.API` | `Dockerfile` | `.` |
| `app-notification` | `matrimony-saas-api` | `SERVICE=Services/Notification/MatrimonialSaaS.Services.Notification.API` | `Dockerfile` | `.` |
| `app-profile` | `matrimony-saas-api` | `SERVICE=Services/Profile/MatrimonialSaaS.Services.Profile.API` | `Dockerfile` | `.` |
| `app-subscription` | `matrimony-saas-api` | `SERVICE=Services/Subscription/MatrimonialSaaS.Services.Subscription.API` | `Dockerfile` | `.` |
| `app-tenant` | `matrimony-saas-api` | `SERVICE=Services/Tenant/MatrimonialSaaS.Services.Tenant.API` | `Dockerfile` | `.` |
| `app-tenant-user` | `matrimony-saas-web` | `APP=web-angular` | `docker/web.Dockerfile` | `.` (web at `web/`) |
| `app-tenant-admin` | `matrimony-saas-web` | `APP=admin-web` | `docker/web.Dockerfile` | `.` |
| `app-super-admin` | `matrimony-saas-web` | `APP=super-admin` | `docker/web.Dockerfile` | `.` |

Manual selection names: backend `gateway,billing,chat,identity,match,notification,profile,subscription,tenant`; frontend `web-angular,admin-web,super-admin` (aliases `tenant-user`, `tenant-admin`). Invalid names fail the `prepare` job with the allowed list.

## Workflows

- `matrimony-saas-platform/.github/workflows/build-images.yml`: central orchestrator.
  - `prepare`: validates event/inputs/payload, resolves source refs to immutable SHAs via GitHub API, generates `images_matrix` / `web_matrix` JSON, decides `push_images` and `latest` eligibility, writes a job summary.
  - `images`: dynamic matrix (`fromJSON`), `fail-fast: false`, parallel (max 6), independent GHA cache `backend-<service>`.
  - `web`: dynamic matrix, `fail-fast: false`, parallel (max 3), independent GHA cache `web-<app>`.
  - `summary`: always runs and reports outcome, refs/SHAs, and selected images.
- `matrimony-saas-api/.github/workflows/dispatch-platform-build.yml`: on `main` push, detects affected backend services (including gateway; shared `src/Shared`, `src/Clients`, `src/Tools`, props/solution/scripts => all 9; docs-only => none) and dispatches `build-images` to the platform repo with `source_sha`, `source_ref`, and `services`.
- `matrimony-saas-web/.github/workflows/dispatch-platform-build.yml`: on `main` push, detects affected Angular apps (`apps/<app>/**`; `libs/**`, root build configs => all 3; e2e/docs-only => none) and dispatches `apps`.

### Change rules summary

| Change | Build |
|---|---|
| One service directory | That service only |
| Multiple service directories | Only those services |
| `src/Shared`, `src/Clients`, `Directory.Build.props`, solution | All 9 backend images |
| Gateway directory | `app-gateway` only |
| One `apps/<app>/**` | That Angular app only |
| `libs/**` or root web build config | All 3 web images |
| `Dockerfile` / `.dockerignore` | All 9 backend images |
| `docker/web.Dockerfile` / `docker/nginx.web.conf` | All 3 web images |
| `build-images.yml` / `scripts/ci/**` | All 12 images |
| Docs-only / e2e-only | No image build |
| Manual selection | Only selected images |
| Pull request | Build only, never push (including fork PR guard) |
| Push to `main` | Build and push affected images |

## Trigger and push rules

| Trigger | Build | Push |
|---|---|---|
| `workflow_dispatch` `push=true` | Selected | Yes |
| `workflow_dispatch` `push=false` | Selected | No |
| `pull_request` | Affected (platform diff) | Never |
| `push` to `main` (platform) | Affected (platform diff) | Yes |
| `repository_dispatch` (`build-images`) | Affected (validated payload) | Yes |

Manual inputs: `scope` (`all|images|web`), `services` (csv or `all`), `apps` (csv or `all`), `push` (bool), `api_ref` (default `main`), `web_ref` (default `main`). Refs are resolved to 40-char SHAs; images are tagged `:<source_sha>` (api SHA for backend, web SHA for web). `latest` is repointed via `imagetools create` only after ARM64 validation on authorized `main` builds. Existing SHA tags are never overwritten (build skipped if tag already exists).

## ARM64 strategy

- Initial: GitHub-hosted `ubuntu-latest` + `docker/setup-qemu-action@v3` + `docker/setup-buildx-action@v3`, `platforms: linux/arm64` (`ARM64_PLATFORM` variable). No AMD64 images published.
- Architecture is verified after build: for pushed images via `docker buildx imagetools inspect` (must contain `linux/arm64` before `latest` is published); for build-only runs via `docker image inspect` architecture `arm64`.
- QEMU emulation is significantly slower than native build (commonly 2–5x for .NET restore/publish and Angular `npm ci`/build). `ARM64_RUNNER` variable (default `ubuntu-latest`) allows switching jobs to a native ARM64 runner (e.g. `ubuntu-24.04-arm`) without workflow changes. Do not enable paid runners without approval.

## Secrets and variables

### GitHub App (preferred, minimum permissions)

Create a GitHub App under owner `avinashcharapale` with repository permissions:
- `Actions: Read and write` (create `repository_dispatch` on `matrimony-saas-platform`)
- `Contents: Read`
- `Metadata: Read` (always granted)

Install it only on `matrimony-saas-platform`. Generate a private key (`.pem`).

### Secrets per repository

| Repository | Secret | Purpose |
|---|---|---|
| `matrimony-saas-api` | `PLATFORM_DISPATCH_APP_ID` | GitHub App ID |
| `matrimony-saas-api` | `PLATFORM_DISPATCH_APP_PRIVATE_KEY` | GitHub App private key (PEM) |
| `matrimony-saas-api` | `SOURCE_REPOS_TOKEN` | Optional temporary fallback PAT (fine-grained, `Actions: Read and write` on `matrimony-saas-platform` only) |
| `matrimony-saas-web` | `PLATFORM_DISPATCH_APP_ID` | Same App ID |
| `matrimony-saas-web` | `PLATFORM_DISPATCH_APP_PRIVATE_KEY` | Same private key |
| `matrimony-saas-web` | `SOURCE_REPOS_TOKEN` | Optional fallback PAT |
| `matrimony-saas-platform` | `SOURCE_REPOS_TOKEN` | Required to check out private `matrimony-saas-api` and `matrimony-saas-web` (`Contents: Read` on both) and to resolve refs in `prepare` |

`GITHUB_TOKEN` is used for GHCR login in the platform workflow (`contents: read`, `packages: write` on build jobs). Ensure workflow permissions allow `packages: write`; if organization policy blocks it, configure a PAT/GitHub App token with `packages: write` and update the login step accordingly. GHCR packages remain private by default.

### Variables (`matrimony-saas-platform`)

| Variable | Default | Purpose |
|---|---|---|
| `ARM64_PLATFORM` | `linux/arm64` | Target platform |
| `ARM64_RUNNER` | `ubuntu-latest` | Runner label; switch to native ARM64 runner when available/approved |

## Security notes

- `repository_dispatch` payloads are validated against an allowlist of source repos, strict keys, SHA format, ref format, and service/app allowlists; the supplied SHA must match the resolved commit of the supplied ref in that source repo.
- Dispatch payloads never contain Dockerfile paths, image names, or shell commands.
- PR builds never push; fork PRs cannot override via inputs.
- `prepare` never interpolates untrusted values into shell commands; values are passed via environment variables to `gh`/`git` with strict regex validation.

## Operational examples

- One service change (`src/Services/Billing/**` push to api `main`) => dispatch `services=["billing"]` => only `app-billing:<sha>` built/pushed.
- Two service changes (`Billing` + `Gateway`) => only `app-billing` and `app-gateway`.
- One Angular app change (`apps/super-admin/**`) => only `app-super-admin:<sha>`.
- Shared library change (`src/Shared/**` or `libs/**`) => all 9 backend or all 3 web images respectively.
- Manual `scope=images, services=billing,gateway, push=false` => build both, publish nothing.
- Pull request to platform => build affected only, publish nothing.
- Push to `main` => build and publish affected only with immutable SHA tag and `latest`.
