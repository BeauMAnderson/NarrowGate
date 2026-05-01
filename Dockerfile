# Narrow Gate Dockerfile
# Multi-stage build for optimized image size

# =============================================================================
# BUILD STAGE
# =============================================================================
FROM --platform=$BUILDPLATFORM golang:1.21-bookworm AS build

WORKDIR /src

# Install build dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    git wget tar build-essential cmake m4 \
    libgmp-dev libidn2-dev libunistring-dev libreadline-dev xxd pkg-config \
    libssl-dev libexpat1-dev libevent-dev ca-certificates && \
    rm -rf /var/lib/apt/lists/*

# Copy source
COPY . .

# Build arguments for cross-compilation
ARG TARGETOS
ARG TARGETARCH
ARG BUILDPLATFORM

# Sync upstream if requested
ARG SYNC_UPSTREAM=1
RUN if [ "$SYNC_UPSTREAM" = "1" ]; then \
    ./scripts/sync-upstream.sh; \
    fi

# Build upstream components
RUN ./scripts/build-upstream.sh --stage /tmp/upstream-stage --skip-sync

# Get version info
ARG VERSION
ARG COMMIT
ARG BUILD_TIME

# Build the Go application
RUN if [ -n "$VERSION" ]; then \
    VERSION_ARG="-X main.version=$VERSION"; \
    fi && \
    if [ -n "$COMMIT" ]; then \
    COMMIT_ARG="-X main.commit=$COMMIT"; \
    fi && \
    if [ -n "$BUILD_TIME" ]; then \
    BUILD_TIME_ARG="-X main.buildTime=$BUILD_TIME"; \
    fi && \
    go build -ldflags "$VERSION_ARG $COMMIT_ARG $BUILD_TIME_ARG" \
    -o /out/narrowgate ./cmd/narrowgate

# =============================================================================
# RUNTIME STAGE
# =============================================================================
FROM debian:12-slim

# Labels
LABEL maintainer="Narrow Gate Contributors <narrowgate@example.com>"
LABEL description="DNS filtering solution with Pi-hole and Unbound"
LABEL org.opencontainers.image.source="https://github.com/narrowgate/narrowgate"

# Install runtime dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl git wget tar gzip \
    php-cli php-sqlite3 php-xml sudo && \
    rm -rf /var/lib/apt/lists/*

# Create non-root user for narrowgate
RUN useradd --system --no-create-home --shell /usr/sbin/nologin narrowgate

# Copy narrowgate binary
COPY --from=build /out/narrowgate /usr/local/bin/narrowgate

# Copy configuration
COPY packaging/config/narrowgate.env /etc/narrowgate/narrowgate.env

# Copy upstream components
COPY --from=build /tmp/upstream-stage/opt/narrowgate/upstream /opt/narrowgate/upstream

# Copy UI and assets
COPY ui-php /opt/narrowgate/ui-php
COPY assets /opt/narrowgate/assets

# Create directories
RUN mkdir -p /opt/narrowgate/lists \
    /var/log/narrowgate \
    /var/log/pihole \
    /var/lib/pihole \
    /etc/pihole \
    && chown -R narrowgate:narrowgate /opt/narrowgate

# Set proper permissions
RUN chmod 755 /usr/local/bin/narrowgate && \
    chmod 750 /etc/narrowgate

# Expose ports
EXPOSE 53/udp 53/tcp 80 443 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8080/healthz || exit 1

# Set secure defaults
USER narrowgate

# Start command
CMD ["bash", "-lc", "php -S 127.0.0.1:9080 -t /opt/narrowgate/ui-php/public /opt/narrowgate/ui-php/router.php & exec /usr/local/bin/narrowgate"]
