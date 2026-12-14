#!/usr/bin/env bash
# End-to-end tests: the real image against a real etcd, in Docker.
#
# The shared-lock container runs the way it runs in production: read-only root
# filesystem, non-root user, no capabilities, no privilege escalation.
#
# Usage: test/e2e/run.sh [suite...]
#   Suites are etcd server versions: v3.5 v3.6 v3.7 (default: all of them).
#   IMAGE=shared-lock:e2e     image to test; built from the working tree unless SKIP_BUILD=1
#   KEEP=1                    leave the containers running after the run
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LOG_DIR="$ROOT/test/e2e/.logs"
IMAGE=${IMAGE:-shared-lock:e2e}
PREFIX="shared-lock-e2e-$$"

# etcd server images, pinned by digest
etcd_image() {
  case "$1" in
    v3.5) echo "gcr.io/etcd-development/etcd:v3.5.33@sha256:89e9d4e344864374bf141d10ac90034e50647f58498ef0b5f0d6e4fd328c58b9" ;;
    v3.6) echo "gcr.io/etcd-development/etcd:v3.6.12@sha256:3c2ced08f23b1183e8bd4613064c3fb6b8db5057a4d1f13c3518c76e357a07a8" ;;
    v3.7) echo "gcr.io/etcd-development/etcd:v3.7.4@sha256:47d217be8ec4ca943954b5f4bf8029ee9bc0ffb05fbe2a44d579a1f640e03ed4" ;;
    *) return 1 ;;
  esac
}

SUITES=("$@")
if [ ${#SUITES[@]} -eq 0 ]; then
  SUITES=(v3.5 v3.6 v3.7)
fi
for suite in "${SUITES[@]}"; do
  etcd_image "$suite" > /dev/null || { echo "unknown suite: $suite (want v3.5, v3.6 or v3.7)" >&2; exit 2; }
done

FAILED=0
CURRENT=""
BASE_URL=""

log() { printf '[%s] %s\n' "$CURRENT" "$*"; }

fail() {
  log "FAIL: $*"
  FAILED=1
  return 1
}

cleanup_suite() {
  local suite=$1
  mkdir -p "$LOG_DIR"
  docker logs "$PREFIX-$suite-app" > "$LOG_DIR/$suite-shared-lock.log" 2>&1 || true
  docker logs "$PREFIX-$suite-etcd" > "$LOG_DIR/$suite-etcd.log" 2>&1 || true
  if [ "${KEEP:-0}" != "1" ]; then
    docker rm -f "$PREFIX-$suite-app" "$PREFIX-$suite-etcd" > /dev/null 2>&1 || true
    docker network rm "$PREFIX-$suite" > /dev/null 2>&1 || true
  fi
}

cleanup_all() {
  for suite in "${SUITES[@]}"; do
    cleanup_suite "$suite"
  done
}
trap cleanup_all EXIT

# request METHOD PATH [BODY] [TTL]: prints "<status> <body>"
request() {
  local method=$1 path=$2 body=${3:-} ttl=${4:-}
  local args=(-sS --max-time 10 -o "$TMP_BODY" -w '%{http_code}' -X "$method" -H 'Content-Type: application/json')
  if [ -n "$ttl" ]; then
    args+=(-H "x-lease-ttl: $ttl")
  fi
  if [ -n "$body" ]; then
    args+=(--data-raw "$body")
  fi
  local code
  code=$(curl "${args[@]}" "$BASE_URL$path")
  printf '%s %s' "$code" "$(cat "$TMP_BODY")"
}

expect_status() {
  local want=$1 got=$2 what=$3
  if [ "${got%% *}" != "$want" ]; then
    fail "$what: want HTTP $want, got '${got}'"
  else
    log "ok: $what (HTTP $want)"
  fi
}

wait_healthy() {
  for _ in $(seq 1 60); do
    if curl -fsS --max-time 2 "$BASE_URL/health" > /dev/null 2>&1; then
      return 0
    fi
    sleep 0.5
  done
  fail "shared-lock did not become healthy"
}

run_suite() {
  local suite=$1
  CURRENT=$suite
  local net="$PREFIX-$suite"

  docker pull -q "$(etcd_image "$suite")" > /dev/null || { fail "cannot pull etcd"; return 1; }
  docker network create "$net" > /dev/null || { fail "cannot create the network"; return 1; }
  docker run -d --name "$PREFIX-$suite-etcd" --network "$net" --network-alias etcd \
    "$(etcd_image "$suite")" \
    etcd --name e2e \
      --data-dir /tmp/etcd \
      --listen-client-urls http://0.0.0.0:2379 \
      --advertise-client-urls http://etcd:2379 > /dev/null || { fail "cannot start etcd"; return 1; }

  docker run -d --name "$PREFIX-$suite-app" --network "$net" \
    --read-only --cap-drop ALL --security-opt no-new-privileges \
    -p 127.0.0.1::8080 \
    -e SHARED_LOCK_ETCD_ADDR_LIST=http://etcd:2379 \
    -e SHARED_LOCK_DEBUG=true \
    "$IMAGE" > /dev/null || { fail "cannot start shared-lock"; return 1; }

  local port
  port=$(docker port "$PREFIX-$suite-app" 8080/tcp | head -1 | sed 's/.*://')
  [ -n "$port" ] || { fail "shared-lock has no published port"; return 1; }
  BASE_URL="http://127.0.0.1:$port"
  log "etcd $(etcd_image "$suite" | sed 's/@.*//'), shared-lock on $BASE_URL"

  wait_healthy || return 1

  local user
  user=$(docker inspect -f '{{.Config.User}}' "$IMAGE")
  [ "$user" = "1010:1010" ] || fail "image user: want 1010:1010, got '$user'"

  local version
  # run_suite is called as `run_suite || ...`, so errexit is off here: check exit codes explicitly
  version=$(docker run --rm "$IMAGE" --version) || { fail "shared-lock --version failed"; return 1; }
  log "version: $version"

  # A new key gets a lease
  local key="e2e-$suite-$RANDOM" res lease_id
  res=$(request POST /lease "{\"key\":\"$key\",\"value\":\"owner-1\"}" 4s)
  expect_status 201 "$res" "create lease" || return 1
  lease_id=${res#* }
  [ -n "$lease_id" ] && [ "$lease_id" != "0" ] || fail "create lease returned no lease ID: '$res'"

  # The same key is locked: accepted, same lease
  res=$(request POST /lease "{\"key\":\"$key\",\"value\":\"owner-2\"}" 4s)
  expect_status 202 "$res" "lease of a locked key"
  [ "${res#* }" = "$lease_id" ] || fail "locked key: want lease ID $lease_id, got '${res#* }'"

  # Keepalive holds the lock past its TTL
  for _ in 1 2 3; do
    sleep 2
    res=$(request POST /keepalive "$lease_id")
    expect_status 200 "$res" "keepalive"
  done
  res=$(request POST /lease "{\"key\":\"$key\"}" 4s)
  expect_status 202 "$res" "lock is held after keepalives"

  # Without keepalives the lock expires and the key can be taken again
  sleep 6
  res=$(request POST /keepalive "$lease_id")
  expect_status 204 "$res" "keepalive of an expired lease"
  res=$(request POST /lease "{\"key\":\"$key\"}" 4s)
  expect_status 201 "$res" "lease after expiry"
  [ "${res#* }" != "$lease_id" ] || fail "lease after expiry reused the old lease ID"

  # Bad input
  res=$(request POST /lease 'not json')
  expect_status 400 "$res" "lease with a malformed body"
  res=$(request POST /keepalive 'abc')
  expect_status 500 "$res" "keepalive with a malformed lease ID"

  # Metrics
  # Read the body first: with pipefail, grep -q exiting early makes curl fail with a write error (23)
  local metrics
  metrics=$(curl -fsS --max-time 10 "$BASE_URL/metrics") || fail "/metrics request failed"
  grep -q '^go_goroutines' <<< "$metrics" || fail "/metrics has no Go runtime metrics"
  log "ok: /metrics"

  # docker stop sends SIGTERM, like Kubernetes: the server shuts down gracefully
  docker stop -t 10 "$PREFIX-$suite-app" > /dev/null || { fail "docker stop failed"; return 1; }
  local exit_code
  exit_code=$(docker inspect -f '{{.State.ExitCode}}' "$PREFIX-$suite-app")
  [ "$exit_code" = "0" ] || fail "graceful shutdown on SIGTERM: want exit code 0, got $exit_code"
  local app_logs
  app_logs=$(docker logs "$PREFIX-$suite-app" 2>&1)
  grep -q 'shutting down' <<< "$app_logs" || fail "no shutdown message in the logs"
  log "ok: graceful shutdown on SIGTERM"
}

if [ "${SKIP_BUILD:-0}" != "1" ]; then
  echo "Building $IMAGE"
  docker build -q --build-arg VERSION=e2e -t "$IMAGE" -f "$ROOT/deployment/docker/Dockerfile" "$ROOT" > /dev/null
fi

TMP_BODY=$(mktemp)
for suite in "${SUITES[@]}"; do
  run_suite "$suite" || FAILED=1
done
rm -f "$TMP_BODY"

if [ "$FAILED" != "0" ]; then
  echo "e2e: FAILED, logs in $LOG_DIR"
  exit 1
fi
echo "e2e: all suites passed (${SUITES[*]})"
