# Contributing to shared-lock

Thank you for your interest in contributing to shared-lock! This document provides guidelines and instructions for contributing.

## Table of Contents

- [Code of Conduct](#code-of-conduct)
- [Getting Started](#getting-started)
- [Development Setup](#development-setup)
- [Making Changes](#making-changes)
- [Testing](#testing)
- [Submitting Changes](#submitting-changes)
- [Releases](#releases)
- [Style Guidelines](#style-guidelines)
- [Project Structure](#project-structure)
- [Community](#community)

## Code of Conduct

This project and everyone participating in it is governed by our [Code of Conduct](CODE_OF_CONDUCT.md). By participating, you are expected to uphold this code.

## Getting Started

### Prerequisites

- Go (the version from [go.mod](go.mod))
- Docker (for the image, the end-to-end tests and a local etcd)
- [golangci-lint](https://golangci-lint.run/) v2
- Linux or macOS

### Fork and Clone

```bash
# Fork the repository on GitHub, then clone your fork
git clone https://github.com/YOUR_USERNAME/shared-lock.git
cd shared-lock

# Add upstream remote
git remote add upstream https://github.com/tentens-tech/shared-lock.git
```

## Development Setup

### Install Dependencies

```bash
# Download Go modules
go mod download

# Optional: install the pre-commit hooks
pre-commit install
```

### Build the Project

```bash
# Build the Docker image
make docker-build

# Or build the binary
make build
```

### Run Locally

```bash
# With a local etcd
docker run -d --name etcd -p 2379:2379 gcr.io/etcd-development/etcd:v3.6.12 \
  etcd --listen-client-urls http://0.0.0.0:2379 --advertise-client-urls http://localhost:2379
SHARED_LOCK_DEBUG=true go run . serve

# Or with the in-memory storage, no etcd needed
make run

# in another shell
curl -i -X POST localhost:8080/lease -H 'x-lease-ttl: 30s' -d '{"key":"smoke"}'
```

[example/client.go](example/client.go) is a client that takes a lock and holds it with keepalives.

## Making Changes

### Branch Naming

Use descriptive branch names:

- `feature/release-endpoint`
- `fix/keepalive-status-code`
- `docs/update-api`
- `refactor/cleanup-storage`

### Commit Messages

Follow the conventional commits specification:

```text
type(scope): short description

Longer description if needed.

Fixes #123
```

Types:

- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation changes
- `refactor`: Code refactoring
- `test`: Adding or updating tests
- `chore`: Maintenance tasks

### Adding Options

When you add an environment variable, an endpoint or a header:

1. Document it in the [README](README.md)
2. Cover it with a unit or e2e test
3. Keep it backwards compatible, or describe the migration in the pull request

## Testing

### Unit Tests

```bash
make test

# Run tests for a specific package
go test -race -v ./internal/application/...
```

### Benchmarks

```bash
make bench
```

CI runs them on every change; compare numbers locally with
[benchstat](https://pkg.go.dev/golang.org/x/perf/cmd/benchstat).

### End-to-end Tests

The e2e tests run the real image against a real etcd in Docker, the way it runs in production (read-only root
filesystem, non-root user, no capabilities). Each suite uses another etcd server version:

```bash
make e2e                     # etcd v3.5, v3.6 and v3.7
make e2e SUITES="v3.6"       # one suite
```

Logs of the last run are in `test/e2e/.logs/`.

## Submitting Changes

### Before Submitting

1. Ensure all tests pass:

   ```bash
   make test
   make e2e
   ```

2. Run linting and the vulnerability check:

   ```bash
   make lint
   make vuln
   gofmt -l .
   go mod tidy
   ```

3. Check for uncommitted changes:

   ```bash
   git status
   ```

### Pull Request Process

1. Update documentation if needed
2. Add tests for new functionality
3. Ensure the CI pipeline passes (the required check is "CI Result")
4. Request review from maintainers
5. Address review feedback
6. Once approved, a maintainer will merge your PR

### Pull Request Checklist

- [ ] Tests pass locally
- [ ] Code follows style guidelines
- [ ] Documentation updated (if applicable)
- [ ] Behavior changes are described in the PR

## Releases

Releases are made by maintainers. Pushing a `vX.Y.Z` tag runs the [release workflow](.github/workflows/release.yml), which:

- runs the unit tests;
- builds linux/amd64 and linux/arm64 binaries and attaches them with `checksums.txt` to a GitHub release;
- pushes a multi-arch image to `ghcr.io/tentens-tech/shared-lock` tagged `vX.Y.Z`, `vX.Y` and `latest`
  (`latest` only for non-prerelease tags);
- attaches an SBOM and provenance attestations, and signs the image with cosign (keyless).

```bash
git tag -s vX.Y.Z -m "vX.Y.Z"
git push origin vX.Y.Z
```

Tags with a suffix, such as `v1.2.0-rc.1`, are published as prereleases.

## Style Guidelines

### Go Code

- Follow the [Go Code Review Comments](https://go.dev/wiki/CodeReviewComments)
- Use `gofmt` for formatting
- Keep functions focused and small
- Add comments for exported functions and types
- Log with logrus, like the existing code
- Return errors from the storage layer, let the HTTP layer pick the status code

### Documentation

- Use clear, concise language
- Include examples where helpful
- Keep the README up to date

### GitHub Actions

- Pin every action by full commit SHA with a version comment, Dependabot keeps them updated
- Give every workflow and job the least permissions it needs

## Project Structure

```text
shared-lock/
├── main.go                     # Entry point
├── deployment/
│   ├── docker/                 # Dockerfile
│   └── kubernetes-example.yaml # Example Kubernetes manifest
├── example/                    # Example client
├── internal/
│   ├── application/            # Lease use cases and the lease cache
│   ├── bootstrap/              # Wiring of storage, cache and application
│   ├── config/                 # Environment variables
│   ├── delivery/               # CLI (cobra) and HTTP server
│   └── infrastructure/         # etcd and mock storage, cache, metrics
├── scripts/                    # Load testing tool
└── test/e2e/                   # End-to-end tests in Docker
```

## Community

### Getting Help

- Open a [GitHub Issue](https://github.com/tentens-tech/shared-lock/issues)
- Check existing issues
- Review the [documentation](README.md)

### Reporting Bugs

Use the [bug report template](.github/ISSUE_TEMPLATE/bug_report.md) and include:

- Steps to reproduce
- Expected vs actual behavior
- Environment details
- Relevant logs

Report security vulnerabilities privately, see [SECURITY.md](SECURITY.md).

### Requesting Features

Use the [feature request template](.github/ISSUE_TEMPLATE/feature_request.md) and describe:

- The problem you're trying to solve
- Your proposed solution
- Alternative approaches considered

## License

By contributing to this project, you agree that your contributions will be licensed under the Apache License 2.0.

---

Thank you for contributing!
