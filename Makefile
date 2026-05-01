# Makefile for Narrow Gate
# Supports: Linux (x64/ARM64), macOS, Windows

.PHONY: all build clean test lint fmt vet install build-upstream sync-upstream docker deb

# Go parameters
GO := go
GOCMD := $(GO)
GOFLAGS := -v
GOTEST := $(GO) test
GOFMT := gofmt
GOVET := $(GO) vet

# Versioning
VERSION := $(shell cat VERSION 2>/dev/null || echo "0.1.0")
COMMIT := $(shell git rev-parse --short HEAD 2>/dev/null || echo "dev")
BUILD_TIME := $(shell date -u +"%Y-%m-%dT%H:%M:%SZ")
LDFLAGS := -X main.version=$(VERSION) -X main.commit=$(COMMIT) -X main.buildTime=$(BUILD_TIME)

# Build output
BUILD_DIR := build
DIST_DIR := dist

# Binary names by platform
BIN_NAME := narrowgate
ifeq ($(OS),Windows_NT)
    BIN_EXT := .exe
else
    BIN_EXT :=
endif

# Default target
all: test lint build

# ============================================================
# BUILD TARGETS
# ============================================================

# Build for current platform
build:
	@mkdir -p $(BUILD_DIR)
	$(GOCMD) build $(GOFLAGS) -ldflags "$(LDFLAGS)" -o $(BUILD_DIR)/$(BIN_NAME)$(BIN_EXT) ./cmd/narrowgate

# Cross-platform builds
build-linux-amd64:
	@mkdir -p $(BUILD_DIR)
	GOOS=linux GOARCH=amd64 $(GOCMD) build $(GOFLAGS) -ldflags "$(LDFLAGS)" -o $(BUILD_DIR)/$(BIN_NAME)-linux-amd64$(BIN_EXT) ./cmd/narrowgate

build-linux-arm64:
	@mkdir -p $(BUILD_DIR)
	GOOS=linux GOARCH=arm64 $(GOCMD) build $(GOFLAGS) -ldflags "$(LDFLAGS)" -o $(BUILD_DIR)/$(BIN_NAME)-linux-arm64$(BIN_EXT) ./cmd/narrowgate

build-darwin-amd64:
	@mkdir -p $(BUILD_DIR)
	GOOS=darwin GOARCH=amd64 $(GOCMD) build $(GOFLAGS) -ldflags "$(LDFLAGS)" -o $(BUILD_DIR)/$(BIN_NAME)-darwin-amd64 ./cmd/narrowgate

build-darwin-arm64:
	@mkdir -p $(BUILD_DIR)
	GOOS=darwin GOARCH=arm64 $(GOCMD) build $(GOFLAGS) -ldflags "$(LDFLAGS)" -o $(BUILD_DIR)/$(BIN_NAME)-darwin-arm64 ./cmd/narrowgate

build-windows:
	@mkdir -p $(BUILD_DIR)
	GOOS=windows GOARCH=amd64 $(GOCMD) build $(GOFLAGS) -ldflags "$(LDFLAGS)" -o $(BUILD_DIR)/$(BIN_NAME)-windows-amd64.exe ./cmd/narrowgate

# Build all platforms
build-all: build-linux-amd64 build-linux-arm64 build-darwin-amd64 build-darwin-arm64 build-windows
	@echo "Build artifacts in $(BUILD_DIR)/"

# ============================================================
# DEVELOPMENT TARGETS
# ============================================================

test:
	$(GOTEST) -v -race -coverprofile=coverage.out ./...

test-coverage: test
	$(GO) tool cover -html=coverage.out -o coverage.html

lint:
	$(GOVET) ./...

fmt:
	$(GOFMT) -w .
	find . -name '*.go' -exec $(GOFMT) -w {} \;

vet:
	$(GOVET) ./...

clean:
	rm -rf $(BUILD_DIR) $(DIST_DIR)
	rm -f coverage.out coverage.html

# ============================================================
# INSTALLATION TARGETS
# ============================================================

# Install binary (requires root on Unix)
install:
	@mkdir -p $(DESTDIR)/usr/local/bin
	cp $(BUILD_DIR)/$(BIN_NAME)$(BIN_EXT) $(DESTDIR)/usr/local/bin/
	@mkdir -p $(DESTDIR)/etc/narrowgate
	@mkdir -p $(DESTDIR)/opt/narrowgate

# Install systemd services (Linux only, requires root)
install-systemd:
	@echo "Installing systemd services..."
	install -D -m 644 packaging/systemd/narrowgate.service $(DESTDIR)/etc/systemd/system/
	install -D -m 644 packaging/systemd/narrowgate-php-ui.service $(DESTDIR)/etc/systemd/system/
	install -D -m 644 packaging/systemd/unbound-narrowgate.service $(DESTDIR)/etc/systemd/system/
	install -D -m 644 packaging/systemd/pihole-ftl.service $(DESTDIR)/etc/systemd/system/
	systemctl daemon-reload

# ============================================================
# UPSTREAM TARGETS
# ============================================================

sync-upstream:
	./scripts/sync-upstream.sh

build-upstream:
	./scripts/build-upstream.sh --stage $(BUILD_DIR)/upstream-stage

# Full rebuild of upstream components
rebuild-upstream: sync-upstream build-upstream
	@echo "Upstream sync and build complete"

# ============================================================
# PACKAGING TARGETS
# ============================================================

docker:
	docker compose build

docker-run:
	docker compose up -d

docker-stop:
	docker compose down

# Debian package (Debian/Ubuntu only)
deb:
	./scripts/build-deb.sh

# ============================================================
# HELP
# ============================================================

help:
	@echo "Narrow Gate Makefile"
	@echo ""
	@echo "Usage: make [target]"
	@echo ""
	@echo "Build targets:"
	@echo "  build            Build for current platform"
	@echo "  build-all        Build for all platforms"
	@echo "  build-linux-amd64  Build for Linux amd64"
	@echo "  build-linux-arm64  Build for Linux ARM64"
	@echo "  build-windows    Build for Windows"
	@echo ""
	@echo "Development targets:"
	@echo "  test             Run tests"
	@echo "  test-coverage    Run tests with coverage report"
	@echo "  lint             Run linter"
	@echo "  fmt              Format code"
	@echo "  vet              Run go vet"
	@echo "  clean            Clean build artifacts"
	@echo ""
	@echo "Upstream targets:"
	@echo "  sync-upstream    Sync upstream repositories"
	@echo "  build-upstream   Build upstream components"
	@echo ""
	@echo "Packaging targets:"
	@echo "  docker           Build Docker image"
	@echo "  docker-run       Start Docker containers"
	@echo "  docker-stop      Stop Docker containers"
	@echo "  deb              Build Debian package"
	@echo ""
	@echo "Installation targets:"
	@echo "  install          Install binary"
	@echo "  install-systemd  Install systemd services"
