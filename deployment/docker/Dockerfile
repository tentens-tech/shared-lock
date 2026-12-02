# shared-lock image.
#
# The builder runs on the build host and cross-compiles for the target
# platform, so a multi-arch build doesn't need emulation.
#
# Base images are pinned by digest. To update, resolve the new digests with
#   docker buildx imagetools inspect golang:1.26-bookworm
#   docker buildx imagetools inspect gcr.io/distroless/static-debian13:nonroot
FROM --platform=$BUILDPLATFORM golang:1.26-bookworm@sha256:ea47ee45f1284d60f9cc09cb2c3bb4f508c256b640bd8bb30342ff13d1adcb52 AS builder

ARG TARGETOS=linux
ARG TARGETARCH
ARG GOPROXY=https://proxy.golang.org
# Version printed by `shared-lock --version`, see the LABEL below
ARG VERSION=dev

WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download && go mod verify
COPY main.go ./
COPY internal ./internal
RUN CGO_ENABLED=0 GOOS=${TARGETOS} GOARCH=${TARGETARCH} \
    go build -trimpath \
      -ldflags="-s -w -X github.com/tentens-tech/shared-lock/internal/delivery.Version=${VERSION}" \
      -o /out/shared-lock .

# The image runs as UID:GID 1010:1010 (override with --build-arg UID=... GID=...).
# distroless has no useradd, so the passwd and group files of the final image
# are written here: root and the app user, both without a login shell.
ARG UID=1010
ARG GID=1010
RUN mkdir -p /out/etc && \
    printf 'root:x:0:0:root:/root:/sbin/nologin\nappuser:x:%s:%s:appuser:/nonexistent:/sbin/nologin\n' "${UID}" "${GID}" > /out/etc/passwd && \
    printf 'root:x:0:\nappuser:x:%s:\n' "${GID}" > /out/etc/group

# distroless/static: no shell, no package manager, only CA certificates and
# tzdata. The binary is static (CGO_ENABLED=0), so nothing else is needed at
# runtime.
FROM gcr.io/distroless/static-debian13:nonroot@sha256:8ce6dd87e9823c5b48dcfb2c8604714ccb351ce59607327bcc4957448da279b5

ARG VERSION=""
ARG UID=1010
ARG GID=1010
LABEL org.opencontainers.image.title="shared-lock" \
      org.opencontainers.image.description="Distributed lock service on top of etcd leases, with an HTTP API" \
      org.opencontainers.image.source="https://github.com/tentens-tech/shared-lock" \
      org.opencontainers.image.url="https://github.com/tentens-tech/shared-lock" \
      org.opencontainers.image.licenses="Apache-2.0" \
      org.opencontainers.image.version="${VERSION}"

# The binary is root-owned and read-only; the image works with a read-only root
# filesystem. /usr/bin/shared-lock is the path used by earlier images, so
# manifests that set `command: [/usr/bin/shared-lock]` keep working.
COPY --from=builder --chown=0:0 --chmod=0555 /out/shared-lock /usr/bin/shared-lock
COPY --from=builder --chown=0:0 --chmod=0644 /out/etc/passwd /out/etc/group /etc/

EXPOSE 8080
# Numeric user so that Kubernetes runAsNonRoot can verify it.
USER ${UID}:${GID}
ENTRYPOINT ["/usr/bin/shared-lock"]
CMD ["serve"]
