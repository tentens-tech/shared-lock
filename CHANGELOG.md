# Changelog

All notable changes to this project are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the project uses [Semantic Versioning](https://semver.org/).
Releases up to v1.1.8 are listed on the [releases page](https://github.com/tentens-tech/shared-lock/releases).

## [Unreleased]

## [1.2.0] - 2026-12-02

### Added

- Multi-arch container image (linux/amd64, linux/arm64) on `ghcr.io/tentens-tech/shared-lock`, signed with cosign,
  with SBOM and provenance; release binaries with checksums and build provenance.
- `shared-lock --version`; the version is set at build time
  (`-ldflags -X github.com/tentens-tech/shared-lock/internal/delivery.Version=...`).
- Docker-based end-to-end tests against etcd v3.5, v3.6 and v3.7, `Makefile`, CI with lint, govulncheck, CodeQL,
  Trivy, dependency review and OpenSSF Scorecard, Dependabot.
- Contributing guide, security policy, code of conduct, issue and pull request templates.

### Changed

- Images are published to `ghcr.io/tentens-tech/shared-lock` on `vX.Y.Z` tags (tags `vX.Y.Z`, `vX.Y`, `vX`,
  `latest`) instead of Docker Hub `1010s/shared-lock` on every push.
- The image is based on `distroless/static` instead of `alpine`, runs as UID:GID `1010:1010` instead of root, works
  with a read-only root filesystem and starts `serve` by default. The binary stays at `/usr/bin/shared-lock`.
  The binary is no longer compressed with UPX.
- Dependencies are updated: etcd client v3.7, gRPC v1.85 and others, fixing known vulnerabilities reported by
  govulncheck. The e2e tests confirm the etcd client works with etcd servers v3.5, v3.6 and v3.7.

### Fixed

- `SHARED_LOCK_STORAGE_TYPE=mock` panicked on the first `/lease` request.
- `SHARED_LOCK_SERVER_READ_TIMEOUT`, `SHARED_LOCK_SERVER_WRITE_TIMEOUT`, `SHARED_LOCK_SERVER_IDLE_TIMEOUT` and
  `SHARED_LOCK_SERVER_SHUTDOWN_TIMEOUT` were ignored and the defaults were always used. They are now parsed as Go
  durations (`30s`, `2m`); an invalid value is logged and the default is used.
- `SIGTERM` (sent by Kubernetes and `docker stop`) killed the process without a graceful shutdown; it now shuts the
  HTTP server down within `SHARED_LOCK_SERVER_SHUTDOWN_TIMEOUT` and exits with status 0, like `SIGINT`.

[Unreleased]: https://github.com/tentens-tech/shared-lock/compare/v1.2.0...HEAD
[1.2.0]: https://github.com/tentens-tech/shared-lock/compare/v1.1.8...v1.2.0
