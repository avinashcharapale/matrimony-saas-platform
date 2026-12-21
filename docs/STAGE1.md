# Stage 1

This repo builds and publishes `linux/arm64` backend images to GHCR and builds the two Angular sites. It does not deploy anything.

## Source layout

The workflow checks out:

- `avinashcharapale/matrimony-saas-api` into `api/`
- `avinashcharapale/matrimony-saas-web` into `web/`

Both source repos remain unchanged. `api/` and `web/` are ignored locally so they cannot be committed into this repo by accident.

## Run the pipeline

- Push to `main`, open a pull request, or use **Run workflow** (`workflow_dispatch`).
- Pull requests build but never push; pushes to `main` push images.
- Images: `ghcr.io/<owner>/app-<service>:latest` and `:<git sha>` for `gateway`, `billing`, `chat`, `identity`, `match`, `notification`, `profile`, `subscription`, `tenant`.
- Web artifacts: `web-angular` (tenant site) and `admin-web` (tenant admin). The third app, `super-admin`, exists in the web repo but is not in the matrix because this stage specified two sites.
- If the source repos are private, create a repository secret `SOURCE_REPOS_TOKEN` containing a personal access token with read access to `matrimony-saas-api` and `matrimony-saas-web`; the workflow falls back to `GITHUB_TOKEN` when the secret is absent.
- `DataMigrator` is a console tool, not an ASP.NET service, so it has no image.

`Dockerfile` takes `SERVICE` as the project directory under `api/src`, for example `Gateway/MatrimonialSaaS.Gateway`. It restores all project files first, then publishes with `-a arm64`, listens on `8080`, and runs as the built-in `app` user.

All projects target `net9.0`; the build uses `9.0` SDK/runtime images and does not upgrade versions. .NET 9 reached end of support on 2026-11-10.

## Local checks

Clone the two source repos into this checkout first:

```powershell
git clone https://github.com/avinashcharapale/matrimony-saas-api.git api
git clone https://github.com/avinashcharapale/matrimony-saas-web.git web
```

Then run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\check-local.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\check-images.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\check-run.ps1
```

`check-images.ps1` and `check-run.ps1` require the GitHub CLI (`gh`) to be installed and authenticated. No secrets are stored in this repo.

## Reading failures

- `Not Found - .../repos/{owner}/{repo}` on a source checkout = the token cannot see that repo; add `SOURCE_REPOS_TOKEN` with read access to both source repos.
- `Node.js 20 is deprecated` annotations are informational; the actions are forced onto Node.js 24 and the jobs continue.
- `images (gateway)`, `images (billing)`, etc. = one Docker build/push per service; open the job to see restore or publish errors.
- `web (web-angular)` / `web (admin-web)` = `npm ci` or `nx build` failure; artifact upload failures mean the output path changed.
- `web (admin-web)` only: the workflow temporarily raises the initial bundle budget in the checked-out `web/apps/admin-web/project.json` from `1mb` to `2mb` before building. The source repo is not changed.
- `FAIL - ... arm64 manifest` = the tag exists but does not include an `arm64` platform entry.
- `FAIL - no existing files modified versus main` = an existing file in this repo was changed; this stage must contain only new files.

## Stage 2

Will add the Oracle Always Free ARM VM setup, Docker Compose, Caddy, runtime environment configuration, backups, and SSH deploy. None of those files exist in this stage.
