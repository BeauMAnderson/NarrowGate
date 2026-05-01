#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAGE_DIR="$ROOT/build/upstream-stage"
DEPS_ROOT="$ROOT/build/deps-root"
DEPS_PREFIX="$DEPS_ROOT/usr/local"
PREFIX_BASE="/opt/narrowgate/upstream"
SKIP_SYNC=0
JOBS=""

usage() {
  cat <<'EOF'
Usage: build-upstream.sh [--stage <dir>] [--skip-sync] [--jobs <n>]

Builds Unbound and Pi-hole FTL from source and stages all upstream assets
under: <stage>/opt/narrowgate/upstream
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --stage) STAGE_DIR="$2"; shift 2 ;;
    --skip-sync) SKIP_SYNC=1; shift ;;
    --jobs) JOBS="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1"; usage; exit 1 ;;
  esac
done

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || { echo "Missing required command: $1" >&2; exit 1; }
}

need_cmd git
need_cmd make
need_cmd cmake
need_cmd gcc
need_cmd wget
need_cmd tar

if [[ -z "$JOBS" ]]; then
  if command -v nproc >/dev/null 2>&1; then
    JOBS="$(nproc)"
  elif command -v getconf >/dev/null 2>&1; then
    JOBS="$(getconf _NPROCESSORS_ONLN)"
  else
    JOBS="2"
  fi
fi

if [[ "$SKIP_SYNC" -ne 1 ]]; then
  "$ROOT/scripts/sync-upstream.sh"
fi

mkdir -p "$STAGE_DIR" "$DEPS_PREFIX" "$ROOT/build/src"

NETTLE_VERSION="3.10.2"
NETTLE_TAR="$ROOT/build/src/nettle-$NETTLE_VERSION.tar.gz"
NETTLE_DIR="$ROOT/build/src/nettle-$NETTLE_VERSION"

if [[ ! -f "$NETTLE_TAR" ]]; then
  wget -O "$NETTLE_TAR" "https://ftp.gnu.org/gnu/nettle/nettle-$NETTLE_VERSION.tar.gz"
fi
if [[ ! -d "$NETTLE_DIR" ]]; then
  tar -xzf "$NETTLE_TAR" -C "$ROOT/build/src"
fi

pushd "$NETTLE_DIR" >/dev/null
./configure --prefix="$DEPS_PREFIX" --libdir="$DEPS_PREFIX/lib" \
  --enable-static --disable-shared --disable-openssl --disable-mini-gmp --disable-gcov --disable-documentation
make -j "$JOBS"
make install
popd >/dev/null

MBEDTLS_VERSION="3.6.4"
MBEDTLS_TAR="$ROOT/build/src/mbedtls-$MBEDTLS_VERSION.tar.gz"
MBEDTLS_DIR="$ROOT/build/src/mbedtls-$MBEDTLS_VERSION"

if [[ ! -f "$MBEDTLS_TAR" ]]; then
  wget -O "$MBEDTLS_TAR" "https://github.com/Mbed-TLS/mbedtls/archive/refs/tags/v$MBEDTLS_VERSION.tar.gz"
fi
if [[ ! -d "$MBEDTLS_DIR" ]]; then
  tar -xzf "$MBEDTLS_TAR" -C "$ROOT/build/src"
fi

pushd "$MBEDTLS_DIR" >/dev/null
sed -i '/#define MBEDTLS_THREADING_C/s*^//**g' include/mbedtls/mbedtls_config.h
sed -i '/#define MBEDTLS_THREADING_PTHREAD/s*^//**g' include/mbedtls/mbedtls_config.h
make -j "$JOBS"
make DESTDIR="$DEPS_ROOT" install
popd >/dev/null

FTL_SRC="$ROOT/upstream/FTL"
FTL_BUILD="$FTL_SRC/cmake"
mkdir -p "$FTL_BUILD"

export PKG_CONFIG_PATH="$DEPS_PREFIX/lib/pkgconfig:$DEPS_PREFIX/lib64/pkgconfig"
export CMAKE_PREFIX_PATH="$DEPS_PREFIX"
export LD_LIBRARY_PATH="$DEPS_PREFIX/lib:$DEPS_PREFIX/lib64"

pushd "$FTL_BUILD" >/dev/null
cmake .. -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX_BASE/pihole-ftl" \
  -DCMAKE_INSTALL_RPATH="$PREFIX_BASE/deps/lib"
cmake --build . -- -j "$JOBS"
DESTDIR="$STAGE_DIR" cmake --install .
popd >/dev/null

UNBOUND_SRC="$ROOT/upstream/unbound"
pushd "$UNBOUND_SRC" >/dev/null
./configure --prefix="$PREFIX_BASE/unbound"
make -j "$JOBS"
make install DESTDIR="$STAGE_DIR"
popd >/dev/null

STAGE_PREFIX="$STAGE_DIR$PREFIX_BASE"
mkdir -p "$STAGE_PREFIX"

copy_tree() {
  local src="$1"
  local dst="$2"
  mkdir -p "$dst"
  tar --exclude='.git' --exclude='.github' -C "$src" -cf - . | tar -C "$dst" -xf -
}

copy_tree "$ROOT/upstream/pi-hole" "$STAGE_PREFIX/pihole-core"
copy_tree "$ROOT/upstream/web" "$STAGE_PREFIX/pihole-web"
copy_tree "$ROOT/upstream/docker-pi-hole" "$STAGE_PREFIX/docker-pi-hole"

mkdir -p "$STAGE_PREFIX/deps"
cp -a "$DEPS_PREFIX/." "$STAGE_PREFIX/deps/"

if [[ -f "$ROOT/upstream/versions.json" ]]; then
  cp -a "$ROOT/upstream/versions.json" "$STAGE_PREFIX/versions.json"
fi

echo "Upstream build staged at: $STAGE_PREFIX"
