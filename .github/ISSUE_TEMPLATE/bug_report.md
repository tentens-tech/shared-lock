---
name: Bug Report
about: Create a report to help us improve shared-lock
title: '[BUG] '
labels: bug
assignees: ''
---

## Bug Description

A clear and concise description of what the bug is.

## Steps to Reproduce

1. Run shared-lock with the configuration '...'
2. Send this request '...'
3. Observe '...'
4. See error

## Expected Behavior

A clear and concise description of what you expected to happen.

## Actual Behavior

A clear and concise description of what actually happened.

## Environment Information

- **shared-lock Version**: [image tag or commit, `shared-lock --version`]
- **Storage**: [etcd version, number of members, TLS or not]
- **Cache**: [`SHARED_LOCK_CACHE_ENABLED` and `SHARED_LOCK_CACHE_SIZE`]
- **Runtime**: [e.g., Kubernetes 1.31, Docker 27, bare Linux]
- **Architecture**: [e.g., amd64, arm64]

## Configuration

The `SHARED_LOCK_*` environment variables you run shared-lock with (sanitize sensitive data):

```text
SHARED_LOCK_ETCD_ADDR_LIST=...
```

## Requests

The requests you send, if relevant:

```sh
curl -X POST http://localhost:8080/lease -H "x-lease-ttl: 10s" -d '{"key": "my-job"}'
```

## Logs

Include relevant logs (run with `SHARED_LOCK_DEBUG=true` if possible):

```text
Paste logs here
```

## Additional Context

Add any other context about the problem here, such as the client, the number of replicas
or the Kubernetes pod spec.

## Checklist

- [ ] I have searched existing issues to ensure this is not a duplicate
- [ ] I have included all relevant configuration and logs
- [ ] I have sanitized any sensitive information
