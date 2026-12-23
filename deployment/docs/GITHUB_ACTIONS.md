# GitHub Actions (Build + Deploy)

## Existing build workflow (already in repo)
- `.github/workflows/build-images.yml` (platform repo): builds ARM64 images and pushes to GHCR.
  - Manual: Actions -> "Build Matrimony Images" -> choose scope/services/apps, `push=true`, refs.
  - Auto: push to `main` or `repository_dispatch` from API/web repos builds affected images only.
- Tags: immutable `<source_sha>` + `latest` (main builds only).

## New deploy workflow
- `.github/workflows/deploy-oracle.yml`: manual SSH deploy to Oracle VM.
- Inputs: `image_tag` (SHA), `service` (all or one), `run_migrations`.

## Required GitHub Secrets (platform repo: matrimony-saas-platform)
| Secret | Purpose |
|---|---|
| `SOURCE_REPOS_TOKEN` | Checkout private `matrimony-saas-api`/`matrimony-saas-web` for builds (Contents read) |
| `ORACLE_VM_HOST` | VM public IP/hostname |
| `ORACLE_VM_USER` | SSH user (e.g. `deploy`) |
| `ORACLE_VM_SSH_KEY` | private SSH key for deploy user |
| `ORACLE_VM_SSH_PORT` | optional, default 22 |
| `GHCR_PULL_USER` | GitHub user for GHCR pull on VM |
| `GHCR_PULL_TOKEN` | PAT with `read:packages` (and SSO authorized if required) |

## Required GitHub Secrets (source repos, for dispatch)
`matrimony-saas-api` and `matrimony-saas-web`:
| Secret | Purpose |
|---|---|
| `PLATFORM_DISPATCH_APP_ID` | GitHub App id (preferred) |
| `PLATFORM_DISPATCH_APP_PRIVATE_KEY` | GitHub App private key |
| `SOURCE_REPOS_TOKEN` | fallback PAT with Actions:write on platform repo |

## Required Variables (platform repo)
| Variable | Default | Purpose |
|---|---|---|
| `ARM64_PLATFORM` | `linux/arm64` | build target |
| `ARM64_RUNNER` | `ubuntu-latest` | set to native arm64 runner when available |

## Permissions / notes
- Build workflow uses `GITHUB_TOKEN` with `packages: write` for GHCR push (ensure repo/org allows).
- Deploy uses SSH key only; no cloud credentials. Keep `production` environment approval enabled.
- Selective builds: change detection is in `scripts/ci/resolve-matrix.js` + dispatch workflows (shared libs -> all affected).
- Manual build examples:
  - one backend: scope=`images`, services=`identity`, push=`true`
  - one frontend: scope=`web`, apps=`admin-web`, push=`true`
  - all: scope=`all`, push=`true`
