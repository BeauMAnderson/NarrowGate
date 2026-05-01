#!/usr/bin/env bash
# =============================================================================
# Upstream Sync Script - Check and report upstream updates
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
UPSTREAM_DIR="$ROOT/upstream"
DRY_RUN="${DRY_RUN:-0}"
FORCE="${FORCE:-0}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

usage() {
  cat <<'EOF'
Usage: check-upstream.sh [OPTIONS]

Check for updates in upstream repositories (Pi-hole, FTL, web, Unbound).

Options:
  --dry-run       Check for updates but don't sync
  --force        Force sync even if no updates detected
  --json         Output results as JSON
  -h, --help     Show this help message

Environment Variables:
  DRY_RUN=1      Check for updates but don't sync
  FORCE=1        Force sync even if no updates detected

Exit Codes:
  0 - Success (with or without updates)
  1 - Error
  2 - Updates found but DRY_RUN=1
  3 - No updates found
EOF
}

log_info() { echo -e "${BLUE}[INFO]${NC} $*"; }
log_success() { echo -e "${GREEN}[OK]${NC} $*"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*"; }

# Parse arguments
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --force) FORCE=1; shift ;;
    --json) JSON_OUTPUT=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
  esac
done

# Upstream repositories to monitor
UPSTREAM_REPOS=(
  "https://github.com/pi-hole/pi-hole"
  "https://github.com/pi-hole/FTL"
  "https://github.com/pi-hole/web"
  "https://github.com/pi-hole/docker-pi-hole"
  "https://github.com/NLnetLabs/unbound"
)

get_latest_commit() {
  local url="$1"
  local branch="${2:-main}"
  
  # Try git ls-remote
  local result
  result=$(git ls-remote "$url" "$branch" 2>/dev/null || echo "")
  
  if [[ -n "$result" ]]; then
    echo "$result" | awk '{print $1}'
  else
    # Fallback to main branch
    result=$(git ls-remote "$url" "main" 2>/dev/null || echo "")
    if [[ -n "$result" ]]; then
      echo "$result" | awk '{print $1}'
    else
      echo ""
    fi
  fi
}

get_repo_info() {
  local url="$1"
  local name
  name=$(basename "$url")
  
  local current=""
  if [[ -d "$UPSTREAM_DIR/$name/.git" ]]; then
    current=$(git -C "$UPSTREAM_DIR/$name" rev-parse HEAD 2>/dev/null || echo "")
  fi
  
  local latest
  latest=$(get_latest_commit "$url" "main")
  
  if [[ -z "$latest" ]]; then
    latest=$(get_latest_commit "$url" "master")
  fi
  
  echo "$name|$url|$current|$latest"
}

check_updates() {
  local has_updates=0
  local update_count=0
  local results=()
  
  log_info "Checking upstream repositories..."
  echo ""
  
  for repo in "${UPSTREAM_REPOS[@]}"; do
    local info
    info=$(get_repo_info "$repo")
    local name url current latest
    name=$(echo "$info" | cut -d'|' -f1)
    url=$(echo "$info" | cut -d'|' -f2)
    current=$(echo "$info" | cut -d'|' -f3)
    latest=$(echo "$info" | cut -d'|' -f4)
    
    if [[ -z "$current" ]]; then
      current="not cloned"
    fi
    
    if [[ "$current" != "$latest" && -n "$latest" ]]; then
      has_updates=1
      update_count=$((update_count + 1))
      
      if [[ -n "${JSON_OUTPUT:-}" ]]; then
        results+=("{\"name\":\"$name\",\"current\":\"$current\",\"latest\":\"$latest\"}")
      else
        echo -e "${YELLOW}Update available for $name${NC}"
        echo "  Current: ${current:0:12}..."
        echo "  Latest:  ${latest:0:12}..."
        echo ""
      fi
    else
      if [[ -n "${JSON_OUTPUT:-}" ]]; then
        results+=("{\"name\":\"$name\",\"current\":\"$current\",\"latest\":\"$latest\",\"status\":\"up-to-date\"}")
      else
        echo -e "${GREEN}Up to date: $name${NC}"
        echo "  Commit: ${current:0:12}..."
        echo ""
      fi
    fi
  done
  
  if [[ -n "${JSON_OUTPUT:-}" ]]; then
    echo "["
    local first=1
    for r in "${results[@]}"; do
      if [[ $first -eq 0 ]]; then echo ","; fi
      echo "  $r"
      first=0
    done
    echo "]"
  fi
  
  return $has_updates
}

# Main execution
main() {
  echo "=============================================="
  echo "  Narrow Gate - Upstream Update Checker"
  echo "=============================================="
  echo ""
  
  # Check if git is available
  if ! command -v git >/dev/null 2>&1; then
    log_error "git is required to check upstream updates"
    exit 1
  fi
  
  # Check for updates
  check_updates
  result=$?
  
  if [[ $result -eq 1 ]]; then
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
      log_warn "Updates found. Run without --dry-run to apply."
      exit 2
    fi
    
    if [[ "${FORCE:-0}" != "1" ]]; then
      echo ""
      read -p "Apply updates? [y/N] " -n 1 -r
      echo ""
      if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "Aborted."
        exit 0
      fi
    fi
    
    log_info "Syncing upstream repositories..."
    "$SCRIPT_DIR/sync-upstream.sh"
    log_success "Upstream sync complete!"
    
    echo ""
    log_info "Build upstream with:"
    echo "  ./scripts/build-upstream.sh --stage ./build/upstream-stage"
    
  else
    log_success "All repositories are up to date!"
  fi
}

main
