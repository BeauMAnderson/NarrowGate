# Build Debian package for Narrow Gate
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT/build"
STAGE_DIR="$BUILD_DIR/deb-stage"
DEB_DIR="$BUILD_DIR/deb"
VERSION="$(cat "$ROOT/VERSION")"
ARCH="${ARCH:-amd64}"

usage() {
  cat <<'EOF'
Usage: build-deb.sh [--arch amd64|arm64] [--stage <dir>]

Builds a Debian package for Narrow Gate.

Options:
  --arch <arch>   Target architecture (amd64, arm64). Default: amd64
  --stage <dir>   Staging directory. Default: build/deb-stage
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --arch) ARCH="$2"; shift 2 ;;
    --stage) STAGE_DIR="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
  esac
done

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || { echo "Missing required command: $1" >&2; exit 1; }
}

need_cmd dpkg-deb
need_cmd tar

# Clean previous build
rm -rf "$STAGE_DIR" "$DEB_DIR"

# Create staging directory structure
mkdir -p "$STAGE_DIR/DEBIAN"
mkdir -p "$STAGE_DIR/etc/narrowgate"
mkdir -p "$STAGE_DIR/etc/pihole"
mkdir -p "$STAGE_DIR/etc/systemd/system/narrowgate.service.d"
mkdir -p "$STAGE_DIR/etc/systemd/system/pihole-ftl.service.d"
mkdir -p "$STAGE_DIR/etc/systemd/system/unbound-narrowgate.service.d"
mkdir -p "$STAGE_DIR/etc/systemd/system/narrowgate-php-ui.service.d"
mkdir -p "$STAGE_DIR/etc/sudoers.d"
mkdir -p "$STAGE_DIR/etc/polkit-1/rules.d"
mkdir -p "$STAGE_DIR/usr/share/narrowgate/upstream"
mkdir -p "$STAGE_DIR/usr/local/bin"
mkdir -p "$STAGE_DIR/opt/narrowgate/assets"
mkdir -p "$STAGE_DIR/opt/narrowgate/ui-php"
mkdir -p "$STAGE_DIR/opt/narrowgate/lists"
mkdir -p "$STAGE_DIR/opt/narrowgate/upstream"
mkdir -p "$STAGE_DIR/var/lib/pihole"
mkdir -p "$STAGE_DIR/var/log/narrowgate"
mkdir -p "$STAGE_DIR/var/log/pihole"

echo "Building upstream components..."
"$ROOT/scripts/build-upstream.sh" --stage "$STAGE_DIR" --skip-sync

echo "Building Narrow Gate binary..."
BUILD_TIME=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
COMMIT=$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo "dev")
go build -ldflags "-X main.version=$VERSION -X main.commit=$COMMIT -X main.buildTime=$BUILD_TIME" \
  -o "$STAGE_DIR/usr/local/bin/narrowgate" "$ROOT/cmd/narrowgate"

echo "Installing configuration files..."
cp "$ROOT/packaging/config/narrowgate.env" "$STAGE_DIR/etc/narrowgate/"
cp "$ROOT/packaging/config/pihole.toml" "$STAGE_DIR/etc/pihole/"
cp "$ROOT/packaging/config/unbound.conf" "$STAGE_DIR/etc/narrowgate/"
cp "$ROOT/packaging/systemd/narrowgate.service" "$STAGE_DIR/etc/systemd/system/"
cp "$ROOT/packaging/systemd/narrowgate-php-ui.service" "$STAGE_DIR/etc/systemd/system/"
cp "$ROOT/packaging/systemd/unbound-narrowgate.service" "$STAGE_DIR/etc/systemd/system/"
cp "$ROOT/packaging/systemd/pihole-ftl.service" "$STAGE_DIR/etc/systemd/system/"
cp "$ROOT/packaging/systemd/narrowgate.service.d/override.conf" "$STAGE_DIR/etc/systemd/system/narrowgate.service.d/"
cp "$ROOT/packaging/systemd/pihole-ftl.service.d/override.conf" "$STAGE_DIR/etc/systemd/system/pihole-ftl.service.d/"
cp "$ROOT/packaging/systemd/unbound-narrowgate.service.d/override.conf" "$STAGE_DIR/etc/systemd/system/unbound-narrowgate.service.d/"
cp "$ROOT/packaging/sudoers.d/narrowgate-update" "$STAGE_DIR/etc/sudoers.d/"
cp "$ROOT/packaging/polkit-1/rules.d/49-narrowgate-update.rules" "$STAGE_DIR/etc/polkit-1/rules.d/"

echo "Installing upstream assets..."
cp -a "$BUILD_DIR/upstream-stage/opt/narrowgate/upstream/." "$STAGE_DIR/opt/narrowgate/upstream/"
if [ -f "$ROOT/upstream/versions.json" ]; then
  cp "$ROOT/upstream/versions.json" "$STAGE_DIR/usr/share/narrowgate/upstream/"
fi

echo "Installing UI and assets..."
cp -a "$ROOT/ui-php/." "$STAGE_DIR/opt/narrowgate/ui-php/"
cp -a "$ROOT/assets/." "$STAGE_DIR/opt/narrowgate/assets/"

# Copy debian postinst
cp "$ROOT/packaging/debian/postinst" "$STAGE_DIR/DEBIAN/"

# Set proper ownership for logs
chmod 750 "$STAGE_DIR/var/log/narrowgate"
chmod 750 "$STAGE_DIR/var/log/pihole"
chmod 755 "$STAGE_DIR/var/lib/pihole"

# Create control file
cat > "$STAGE_DIR/DEBIAN/control" <<EOF
Package: narrowgate
Version: $VERSION
Section: net
Priority: optional
Maintainer: Narrow Gate Contributors <narrowgate@example.com>
Homepage: https://github.com/narrowgate/narrowgate
Description: DNS filtering solution with Pi-hole and Unbound
 A self-hosted DNS filtering solution combining Pi-hole FTL,
 Unbound DNS resolver, and a lightweight web UI for network-wide
 ad and tracker blocking.
Architecture: $ARCH
Depends: ca-certificates, curl, git, php-cli (>= 7.4), sudo,
         libssl3, libsqlite3-0
EOF

# Create conffiles list
cat > "$STAGE_DIR/DEBIAN/conffiles" <<EOF
/etc/narrowgate/narrowgate.env
/etc/narrowgate/unbound.conf
/etc/pihole/pihole.toml
EOF

# Create postinst executable
chmod 755 "$STAGE_DIR/DEBIAN/postinst"

echo "Building package..."
mkdir -p "$DEB_DIR"
dpkg-deb --build --rootcmd-group="$ARCH" "$STAGE_DIR" "$DEB_DIR/narrowgate_${VERSION}_${ARCH}.deb"

echo "Package created: $DEB_DIR/narrowgate_${VERSION}_${ARCH}.deb"
