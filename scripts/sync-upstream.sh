#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UPSTREAM_DIR="$ROOT/upstream"
if ! command -v git >/dev/null 2>&1; then
  echo "git is required to sync upstream repositories." >&2
  exit 1
fi

mkdir -p "$UPSTREAM_DIR"

repos=(
  "https://github.com/pi-hole/pi-hole"
  "https://github.com/pi-hole/FTL"
  "https://github.com/pi-hole/web"
  "https://github.com/pi-hole/docker-pi-hole"
  "https://github.com/NLnetLabs/unbound"
)

sync_repo() {
  local url="$1"
  local name
  name="$(basename "$url")"
  local dir="$UPSTREAM_DIR/$name"

  if [[ -d "$dir/.git" ]]; then
    git -C "$dir" fetch --tags --prune
    git -C "$dir" pull --ff-only
  else
    git clone "$url" "$dir"
  fi
}

for repo in "${repos[@]}"; do
  sync_repo "$repo"
done

versions_file="$UPSTREAM_DIR/versions.json"
{
  echo "{"
  echo "  \"generatedAt\": \"$(date -u +"%Y-%m-%dT%H:%M:%SZ")\","
  echo "  \"repos\": {"
  first=1

  for repo in "${repos[@]}"; do
    name="$(basename "$repo")"
    dir="$UPSTREAM_DIR/$name"
    sha="$(git -C "$dir" rev-parse HEAD)"
    desc="$(git -C "$dir" describe --tags --always)"
    prefix=""
    if [[ "$first" -ne 1 ]]; then
      prefix=","
    fi
    first=0
    echo "    ${prefix}\"$name\": { \"url\": \"$repo\", \"commit\": \"$sha\", \"describe\": \"$desc\" }"
  done
  echo "  }"
  echo "}"
} > "$versions_file"

echo "Upstream repos synced to $UPSTREAM_DIR"
