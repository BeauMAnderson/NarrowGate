#!/usr/bin/env bash
set -euo pipefail

REPO_URL="${REPO_URL:-}"
REF="${REF:-main}"
INSTALL_DIR="${INSTALL_DIR:-/opt/narrowgate}"
SKIP_UPSTREAM="${SKIP_UPSTREAM:-0}"

usage() {
  cat <<'EOF'
Usage: install.sh [--repo <git-url>] [--ref <branch|tag|sha>] [--skip-upstream] [--yes]

Required:
  --yes              Acknowledge installation actions (packages, services).

Optional:
  --repo             Git repo URL (default: env REPO_URL or auto-detected).
  --ref              Git ref to checkout (default: main).
  --skip-upstream    Skip syncing upstream repos.
EOF
}

YES=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo) REPO_URL="$2"; shift 2 ;;
    --ref) REF="$2"; shift 2 ;;
    --skip-upstream) SKIP_UPSTREAM=1; shift ;;
    --yes) YES=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1"; usage; exit 1 ;;
  esac
done

if [[ "$YES" -ne 1 ]]; then
  echo "Refusing to proceed without --yes (installs packages and services)."
  exit 1
fi

if [[ -z "$REPO_URL" ]]; then
  echo "REPO_URL not set. Provide --repo <git-url>."
  exit 1
fi

if [[ "$(id -u)" -ne 0 ]]; then
  SUDO="sudo"
else
  SUDO=""
fi

if [[ ! -f /etc/os-release ]]; then
  echo "Unsupported OS (missing /etc/os-release)."
  exit 1
fi

. /etc/os-release
case "$ID" in
  debian|ubuntu) ;;
  *) echo "Unsupported distro: $ID (Debian/Ubuntu only)"; exit 1 ;;
esac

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
  echo "Installing dependencies: ${missing[*]}"
  $SUDO apt-get update
  $SUDO apt-get install -y "${missing[@]}"
else
  echo "All dependencies already installed."
fi

OWNER_USER="${SUDO_USER:-$(id -un)}"
OWNER_GROUP="$(id -gn "$OWNER_USER" 2>/dev/null || id -gn)"

if [[ ! -d "$INSTALL_DIR/.git" ]]; then
  $SUDO mkdir -p "$INSTALL_DIR"
  $SUDO chown -R "$OWNER_USER":"$OWNER_GROUP" "$INSTALL_DIR"
  git clone "$REPO_URL" "$INSTALL_DIR"
fi

cd "$INSTALL_DIR"
git fetch --tags --prune
git checkout "$REF"
git pull --ff-only

if [[ "$SKIP_UPSTREAM" -ne 1 ]]; then
  ./scripts/sync-upstream.sh
fi

echo "Building upstream (Unbound + Pi-hole FTL)..."
STAGE_DIR="$INSTALL_DIR/build/upstream-stage"
./scripts/build-upstream.sh --stage "$STAGE_DIR" --skip-sync

echo "Installing upstream artifacts..."
$SUDO mkdir -p /opt/narrowgate/upstream
$SUDO cp -a "$STAGE_DIR/opt/narrowgate/upstream/." /opt/narrowgate/upstream/

if ! id unbound >/dev/null 2>&1; then
  $SUDO useradd --system --no-create-home --shell /usr/sbin/nologin unbound
fi
if ! id pihole >/dev/null 2>&1; then
  $SUDO useradd --system --no-create-home --shell /usr/sbin/nologin pihole
fi
if ! id narrowgate >/dev/null 2>&1; then
  $SUDO useradd --system --no-create-home --shell /usr/sbin/nologin narrowgate
fi

$SUDO usermod -a -G pihole narrowgate || true

$SUDO install -d -m 750 /etc/narrowgate
$SUDO install -d -m 755 /etc/pihole /var/lib/pihole /var/log/narrowgate /var/log/pihole
$SUDO chown -R pihole:pihole /var/lib/pihole /var/log/pihole
$SUDO chown -R unbound:unbound /var/log/narrowgate
$SUDO chown root:pihole /etc/pihole
$SUDO chmod 775 /etc/pihole
$SUDO chown root:narrowgate /etc/narrowgate

echo "Building Narrow Gate..."
VERSION="$(cat VERSION)"
COMMIT="$(git rev-parse --short HEAD || echo dev)"
BUILD_TIME="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
TMP_BIN="$(mktemp -d)/narrowgate"
go build -ldflags "-X main.version=$VERSION -X main.commit=$COMMIT -X main.buildTime=$BUILD_TIME" \
  -o "$TMP_BIN" ./cmd/narrowgate
$SUDO install -m 755 "$TMP_BIN" /usr/local/bin/narrowgate

$SUDO install -D -m 644 packaging/systemd/narrowgate.service /etc/systemd/system/narrowgate.service
$SUDO install -D -m 644 packaging/systemd/narrowgate-php-ui.service /etc/systemd/system/narrowgate-php-ui.service
$SUDO install -D -m 644 packaging/systemd/narrowgate-update.service /etc/systemd/system/narrowgate-update.service
$SUDO install -D -m 644 packaging/config/narrowgate.env /etc/narrowgate/narrowgate.env
$SUDO install -D -m 644 packaging/systemd/unbound-narrowgate.service /etc/systemd/system/unbound-narrowgate.service
$SUDO install -D -m 644 packaging/systemd/pihole-ftl.service /etc/systemd/system/pihole-ftl.service
$SUDO install -D -m 644 packaging/config/unbound.conf /etc/narrowgate/unbound.conf
$SUDO install -D -m 644 packaging/config/pihole.toml /etc/pihole/pihole.toml
$SUDO install -D -m 644 packaging/systemd/narrowgate.service.d/override.conf /etc/systemd/system/narrowgate.service.d/override.conf
$SUDO install -D -m 644 packaging/systemd/unbound-narrowgate.service.d/override.conf /etc/systemd/system/unbound-narrowgate.service.d/override.conf
$SUDO install -D -m 644 packaging/systemd/pihole-ftl.service.d/override.conf /etc/systemd/system/pihole-ftl.service.d/override.conf
$SUDO install -D -m 440 packaging/sudoers.d/narrowgate-update /etc/sudoers.d/narrowgate-update
if [[ -d /etc/polkit-1/rules.d ]]; then
  $SUDO install -D -m 644 packaging/polkit-1/rules.d/49-narrowgate-update.rules /etc/polkit-1/rules.d/49-narrowgate-update.rules
fi

if [[ -f upstream/versions.json ]]; then
  $SUDO install -D -m 644 upstream/versions.json /usr/share/narrowgate/upstream/versions.json
fi
echo "Syncing UI and assets..."
$SUDO mkdir -p /opt/narrowgate/ui-php /opt/narrowgate/assets /opt/narrowgate/lists
$SUDO cp -a ui-php/. /opt/narrowgate/ui-php/
$SUDO cp -a assets/. /opt/narrowgate/assets/
$SUDO chown -R narrowgate:narrowgate /opt/narrowgate/ui-php /opt/narrowgate/assets /opt/narrowgate/lists

set_env_kv() {
  local file="$1"
  local key="$2"
  local val="$3"
  if grep -q "^${key}=" "$file"; then
    $SUDO sed -i "s|^${key}=.*|${key}=${val}|" "$file"
  else
    echo "${key}=${val}" | $SUDO tee -a "$file" >/dev/null
  fi
}

detect_interfaces() {
  local all
  if command -v ip >/dev/null 2>&1; then
    all="$(ip -o link show | awk -F': ' '{print $2}' | grep -v '^lo$' || true)"
  else
    all="$(ls /sys/class/net 2>/dev/null | grep -v '^lo$' || true)"
  fi
  local wired
  wired="$(echo "$all" | grep -E '^(e|en|eth|eno|ens|enp)' || true)"
  if [[ -n "$wired" ]]; then
    echo "$wired"
  else
    echo "$all"
  fi
}

choose_interface() {
  local list
  list="$(detect_interfaces)"
  if [[ -z "$list" ]]; then
    echo ""
    return
  fi
  local default_if
  default_if="$(echo "$list" | head -n1)"
  if [[ -t 0 ]]; then
    echo "Select LAN interface for DNS listening (default: $default_if):"
    local i=1
    while IFS= read -r iface; do
      echo "  [$i] $iface"
      i=$((i+1))
    done <<< "$list"
    printf "Enter choice [1-%d] or press Enter for default: " $((i-1))
    read -r choice
    if [[ -z "$choice" ]]; then
      echo "$default_if"
      return
    fi
    if [[ "$choice" =~ ^[0-9]+$ ]]; then
      echo "$list" | sed -n "${choice}p"
      return
    fi
  fi
  echo "$default_if"
}

configure_ftl_listen() {
  local iface="$1"
  if [[ -n "$iface" && -f /etc/pihole/pihole.toml ]]; then
    $SUDO sed -i 's/^listeningMode = .*/listeningMode = "SINGLE"/' /etc/pihole/pihole.toml
    $SUDO sed -i "s/^interface = .*/interface = \"$iface\"/" /etc/pihole/pihole.toml
    $SUDO sed -i 's/^port = .*/port = 53/' /etc/pihole/pihole.toml
  fi
}

configure_ui_credentials() {
  local envfile="/etc/narrowgate/narrowgate.env"
  local user pass
  user="$(grep '^NARROWGATE_UI_USER=' "$envfile" | cut -d= -f2-)"
  pass="$(grep '^NARROWGATE_UI_PASS=' "$envfile" | cut -d= -f2-)"
  if [[ -z "$user" ]]; then
    user="admin"
    set_env_kv "$envfile" "NARROWGATE_UI_USER" "$user"
  fi
  if [[ -z "$pass" ]]; then
    if [[ -t 0 ]]; then
      printf "Set Narrow Gate UI password for user '%s': " "$user"
      read -r pass
    fi
    if [[ -z "$pass" ]]; then
      pass="$(openssl rand -base64 16)"
      echo "Generated UI password: $pass"
    fi
    set_env_kv "$envfile" "NARROWGATE_UI_PASS" "$pass"
  fi
}
ensure_api_token() {
  local tokenFile="/etc/narrowgate/api.token"
  if [[ ! -s "$tokenFile" ]]; then
    local token
    token="$(openssl rand -hex 32)"
    echo "$token" | $SUDO tee "$tokenFile" >/dev/null
  fi
  $SUDO chown root:narrowgate "$tokenFile"
  $SUDO chmod 640 "$tokenFile"
}

ensure_users_json() {
  local usersFile="/etc/narrowgate/users.json"
  if [[ -s "$usersFile" ]]; then
    $SUDO chown root:narrowgate "$usersFile"
    $SUDO chmod 640 "$usersFile"
    return
  fi
  local envfile="/etc/narrowgate/narrowgate.env"
  local user pass
  user="$(grep '^NARROWGATE_UI_USER=' "$envfile" | cut -d= -f2-)"
  pass="$(grep '^NARROWGATE_UI_PASS=' "$envfile" | cut -d= -f2-)"
  if [[ -z "$user" || -z "$pass" ]]; then
    echo "Missing UI credentials; skipping users.json creation."
    return
  fi
  local tmp
  tmp="$(mktemp)"
  NG_USER="$user" NG_PASS="$pass" php -r 'echo json_encode(["users"=>[["username"=>getenv("NG_USER"),"hash"=>password_hash(getenv("NG_PASS"), PASSWORD_DEFAULT)]]], JSON_PRETTY_PRINT);' > "$tmp"
  $SUDO install -m 640 "$tmp" "$usersFile"
  rm -f "$tmp"
  $SUDO chown root:narrowgate "$usersFile"
}

configure_tls() {
  local cert="/etc/narrowgate/tls/server.crt"
  local key="/etc/narrowgate/tls/server.key"
  $SUDO install -d -m 755 /etc/narrowgate/tls
  if [[ ! -f "$cert" || ! -f "$key" ]]; then
    echo "Generating self-signed TLS certificate..."
    $SUDO openssl req -x509 -nodes -newkey rsa:2048 -days 825 \
      -subj "/CN=narrowgate.local" \
      -keyout "$key" -out "$cert"
    $SUDO chmod 600 "$key"
    $SUDO chmod 644 "$cert"
  fi
}

LAN_IFACE="$(choose_interface)"
if [[ -n "$LAN_IFACE" ]]; then
  echo "Configuring FTL to listen on: $LAN_IFACE"
  configure_ftl_listen "$LAN_IFACE"
fi
configure_ui_credentials
set_env_kv /etc/narrowgate/narrowgate.env NARROWGATE_REPO_URL "$REPO_URL"
ensure_api_token
ensure_users_json
configure_tls

$SUDO systemctl daemon-reload
$SUDO systemctl enable --now unbound-narrowgate
$SUDO systemctl enable --now pihole-ftl
$SUDO systemctl enable --now narrowgate-php-ui
$SUDO systemctl enable --now narrowgate

echo "Install complete. Service status:"
$SUDO systemctl --no-pager status narrowgate || true
