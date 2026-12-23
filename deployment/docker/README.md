Deployment Dockerfiles.
- backend/Dockerfile: parameterized .NET 9 ARM64 build (ARG SERVICE=...). Same as repo root Dockerfile.
- frontend/Dockerfile: parameterized Angular/Nx build (ARG APP=..., ARG BASE_HREF=/). Same as docker/web.Dockerfile with BASE_HREF support for /admin path hosting.
Use root Dockerfiles for CI (already wired) or these copies; keep them in sync.
