# Security Policy

## Supported Versions

Security fixes are released for the latest minor version.

| Version        | Supported          |
| -------------- | ------------------ |
| latest release | :white_check_mark: |
| older releases | :x:                |

## Reporting a Vulnerability

We take security bugs seriously. We appreciate your efforts to responsibly disclose your findings, and will make every effort to acknowledge your contributions.

### How to Report

**Please do not report security vulnerabilities through public GitHub issues.**

Instead, report them privately through GitHub Security Advisories:
[**Report a vulnerability**](https://github.com/tentens-tech/shared-lock/security/advisories/new)
(the "Security" tab of the repository, then "Report a vulnerability").

Please include the following information in your report:

- **Type of issue** (e.g., denial of service, information disclosure, privilege escalation)
- **Full paths of source file(s)** related to the manifestation of the issue
- **Location of the affected source code** (tag/branch/commit or direct URL)
- **Any special configuration required** to reproduce the issue (environment variables, etcd setup)
- **Step-by-step instructions** to reproduce the issue
- **Proof-of-concept or exploit code** (if possible)
- **Impact of the issue**, including how an attacker might exploit the issue

### What to Expect

- **Acknowledgment**: We will acknowledge receipt of your vulnerability report within 48 hours.
- **Communication**: We will keep you informed about our progress throughout the process.
- **Resolution**: We aim to resolve critical issues within 90 days of the initial report.
- **Credit**: If you would like, we will credit you in any public disclosure of the vulnerability.

## Verifying Releases

Every release image is built by the [release workflow](.github/workflows/release.yml) and published to
`ghcr.io/tentens-tech/shared-lock`. Images are signed with [cosign](https://github.com/sigstore/cosign)
using keyless signing (Sigstore, GitHub OIDC identity), so there is no key to manage.

### Image signature

```sh
cosign verify ghcr.io/tentens-tech/shared-lock:v1.2.0 \
  --certificate-identity-regexp '^https://github.com/tentens-tech/shared-lock/\.github/workflows/release\.yml@refs/tags/v' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

Replace `v1.2.0` with the tag you run. For reproducible deployments, pin the image by digest
(`ghcr.io/tentens-tech/shared-lock@sha256:...`).

### Build provenance

Images and release binaries have a GitHub build provenance attestation:

```sh
gh attestation verify oci://ghcr.io/tentens-tech/shared-lock:v1.2.0 --repo tentens-tech/shared-lock
gh attestation verify shared-lock_v1.2.0_linux_amd64.tar.gz --repo tentens-tech/shared-lock
```

The images also carry the BuildKit provenance attestation (`mode=max`).

### SBOM

Images are published with an SPDX SBOM attached as an OCI attestation. Inspect it with:

```sh
docker buildx imagetools inspect ghcr.io/tentens-tech/shared-lock:v1.2.0 \
  --format '{{ json .SBOM }}'
```

### Binary checksums

Release binaries come with a `checksums.txt` file:

```sh
sha256sum --check --ignore-missing checksums.txt
```

## Security Considerations

### HTTP API

`/lease`, `/keepalive`, `/health` and `/metrics` are served on `SHARED_LOCK_SERVER_PORT` (default `8080`) without
authentication or TLS.

- Anyone who can reach the port can take any lock, and anyone who knows a lease ID can keep it alive. Expose the
  service only to the applications that use it: keep it cluster-internal and restrict access with network policies.
- `SHARED_LOCK_PPROF_ENABLED=true` serves `/debug/pprof/` on the same port. Enable it only while debugging.

### etcd

- Use TLS to etcd (`SHARED_LOCK_ETCD_TLS=true`). With etcd authentication, give shared-lock a user that can access
  only the `/shared-lock/` prefix.
- Lock values are stored in etcd as sent by clients: don't put secrets in them.

## Security Best Practices

### For Operators

1. **Keep Updated**: Regularly update to the latest version
2. **Verify Images**: Verify the cosign signature and pin images by digest
3. **Network Policies**: Restrict access to the metrics port
4. **Least Privilege**: Run as non-root with `readOnlyRootFilesystem`, `allowPrivilegeEscalation: false` and dropped capabilities
   (the published image already runs as UID `1010`, see [deployment/kubernetes-example.yaml](deployment/kubernetes-example.yaml))

### For Contributors

1. **Dependency Scanning**: Dependabot and dependency review keep dependencies up to date
2. **Code Review**: All changes require code review before merging
3. **Security Testing**: Include security-focused tests for new features
4. **Static Analysis**: golangci-lint (with gosec), govulncheck, CodeQL and Trivy run as part of CI

## Security Updates

Security updates will be released as patch versions and announced via:

- GitHub Security Advisories
- Release notes

## Attribution

We would like to thank the following individuals for responsibly disclosing security issues:

*None yet - be the first!*
