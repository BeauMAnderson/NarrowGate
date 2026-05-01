#!/usr/bin/env bash
set -euo pipefail

ROOT="/opt/narrowgate"
if [[ -d "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)" ]]; then
  ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi

if [[ "$(id -u)" -ne 0 ]]; then
  SUDO="sudo"
else
  SUDO=""
fi

deps=(
  ca-certificates curl git wget tar build-essential cmake m4
  libgmp-dev libidn2-dev libunistring-dev libreadline-dev xxd pkg-config
  libssl-dev libexpat1-dev libevent-dev golang-go openssl iproute2 php-cli sudo
)

missing=()
for pkg in "${deps[@]}"; do
  dpkg -s "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
done

if [[ "${#missing[@]}" -gt 0 ]]; then
  $SUDO apt-get update
  $SUDO apt-get install -y "${missing[@]}"
fi

cd "$ROOT"
git fetch --tags --prune
git pull --ff-only

./scripts/sync-upstream.sh
./scripts/build-upstream.sh --stage "$ROOT/build/upstream-stage" --skip-sync

echo "Installing upstream artifacts..."
$SUDO mkdir -p /opt/narrowgate/upstream
$SUDO cp -a "$ROOT/build/upstream-stage/opt/narrowgate/upstream/." /opt/narrowgate/upstream/

VERSION="$(cat VERSION)"
COMMIT="$(git rev-parse --short HEAD || echo dev)"
BUILD_TIME="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
TMP_BIN="$(mktemp -d)/narrowgate"
go build -ldflags "-X main.version=$VERSION -X main.commit=$COMMIT -X main.buildTime=$BUILD_TIME" \
  -o "$TMP_BIN" ./cmd/narrowgate
$SUDO install -m 755 "$TMP_BIN" /usr/local/bin/narrowgate

echo "Syncing UI and assets..."
$SUDO mkdir -p /opt/narrowgate/ui-php /opt/narrowgate/assets
$SUDO cp -a "$ROOT/ui-php/." /opt/narrowgate/ui-php/
$SUDO cp -a "$ROOT/assets/." /opt/narrowgate/assets/
$SUDO mkdir -p /opt/narrowgate/lists
$SUDO chown -R narrowgate:narrowgate /opt/narrowgate/ui-php /opt/narrowgate/assets /opt/narrowgate/lists || true

$SUDO systemctl daemon-reload
$SUDO systemctl restart unbound-narrowgate
$SUDO systemctl restart pihole-ftl
$SUDO systemctl restart narrowgate-php-ui
$SUDO systemctl restart narrowgate

echo "Update complete."
