# Stage 1

Stage 1 builds and publishes 12 `linux/arm64` Docker images to GHCR (9 backend + 3 Angular) with selective cross-repository change detection. It does not deploy anything.

- Current workflow, image catalog, secrets/variables and ARM64 strategy: [ci-cd-stage1.md](ci-cd-stage1.md)
- Future Stage 2 planning (no deployment files yet): [stage2-deployment-checklist.md](stage2-deployment-checklist.md)
