# matrimony-saas-platform

Stage 1 CI/CD: selective Docker image builds for `linux/arm64`, published to GHCR as immutable SHA tags (plus `latest` on authorized `main` builds). Oracle Cloud deployment is intentionally out of scope until the VM is provisioned.

- [Stage 1 CI/CD guide](docs/ci-cd-stage1.md)

## Images (12 total)

Backend (`Dockerfile`, `SERVICE` build arg): `app-gateway`, `app-billing`, `app-chat`, `app-identity`, `app-match`, `app-notification`, `app-profile`, `app-subscription`, `app-tenant`.
Frontend (`docker/web.Dockerfile`, `APP` build arg): `app-tenant-user` (`web-angular`), `app-tenant-admin` (`admin-web`), `app-super-admin` (`super-admin`).
