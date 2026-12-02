BINARY ?= shared-lock
IMAGE  ?= ghcr.io/tentens-tech/shared-lock
VERSION ?= $(shell git describe --tags --always --dirty 2>/dev/null || echo dev)
# Set with -ldflags -X; printed by `shared-lock --version`
VERSION_VAR := github.com/tentens-tech/shared-lock/internal/delivery.Version

.DEFAULT_GOAL := help
.PHONY: help build run test bench lint vuln docker-build e2e clean

help: ## Show this help
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-14s %s\n", $$1, $$2}'

build: ## Build the binary
	CGO_ENABLED=0 go build -trimpath -ldflags="-s -w -X $(VERSION_VAR)=$(VERSION)" -o $(BINARY) .

run: ## Run the server with the in-memory mock storage (no etcd needed)
	SHARED_LOCK_STORAGE_TYPE=mock SHARED_LOCK_DEBUG=true go run . serve

test: ## Run unit tests with the race detector, writes coverage.out
	go test -race -coverprofile=coverage.out -covermode=atomic ./...
	go tool cover -func=coverage.out | tail -1

bench: ## Run the benchmarks
	go test -run '^$$' -bench=. -benchmem ./...

lint: ## Run golangci-lint
	golangci-lint run ./...

vuln: ## Check dependencies and stdlib for known vulnerabilities
	go run golang.org/x/vuln/cmd/govulncheck@v1.10.0 ./...

docker-build: ## Build the docker image, e.g. make docker-build IMAGE=shared-lock
	docker build --build-arg VERSION=$(VERSION) -t $(IMAGE):$(VERSION) -f deployment/docker/Dockerfile .

e2e: ## Run the docker end-to-end tests against etcd, e.g. make e2e SUITES="v3.5 v3.6"
	test/e2e/run.sh $(SUITES)

clean: ## Remove build outputs and e2e logs
	rm -f $(BINARY) coverage.out junit.xml
	rm -rf test/e2e/.logs
