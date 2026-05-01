#!/usr/bin/env bash
# =============================================================================
# Narrow Gate - Git Push Script
# Initialize and push to a new GitHub repository
# =============================================================================
#
# Usage:
#   ./scripts/git-push.sh --repo "https://github.com/your-org/narrowgate"
#   ./scripts/git-push.sh --repo "https://github.com/your-org/narrowgate" --branch main
#
# =============================================================================

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Default values
REPO_URL=""
BRANCH="main"
COMMIT_MESSAGE=""
FORCE_PUSH=false
OPEN_BROWSER=false
CREATE_REPO=false
TOKEN=""

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --repo) REPO_URL="$2"; shift 2 ;;
        --branch) BRANCH="$2"; shift 2 ;;
        --message) COMMIT_MESSAGE="$2"; shift 2 ;;
        --force) FORCE_PUSH=true; shift ;;
        --open) OPEN_BROWSER=true; shift ;;
        --create-repo) CREATE_REPO=true; shift ;;
        --token) TOKEN="$2"; shift 2 ;;
        -h|--help)
            echo "Usage: $0 [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  --repo <url>         GitHub repository URL (required)"
            echo "  --branch <name>      Branch to push to (default: main)"
            echo "  --message <msg>      Commit message"
            echo "  --force              Force push"
            echo "  --open               Open repo in browser after push"
            echo "  --create-repo        Create repo if it doesn't exist"
            echo "  --token <token>      GitHub personal access token"
            echo "  -h, --help           Show this help"
            exit 0
            ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

log_section() {
    echo ""
    echo -e "${MAGENTA}============================================================${NC}"
    echo -e "${MAGENTA}  $1${NC}"
    echo -e "${MAGENTA}============================================================${NC}"
    echo ""
}

log_step() { echo -e "${BLUE}[*] $1${NC}"; }
log_ok() { echo -e "${GREEN}[+] $1${NC}"; }
log_warn() { echo -e "${YELLOW}[!] $1${NC}"; }
log_error() { echo -e "${RED}[-] $1${NC}"; }

# Get GitHub token from environment if not provided
if [[ -z "$TOKEN" ]]; then
    TOKEN="${GITHUB_TOKEN:-}"
fi

# Get script directory and project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

log_section "Narrow Gate - Git Push Script"

# Validate repository URL
if [[ -z "$REPO_URL" ]]; then
    log_error "Repository URL is required"
    echo "Usage: $0 --repo https://github.com/your-org/narrowgate"
    exit 1
fi

# Validate GitHub URL format
if [[ ! "$REPO_URL" =~ ^https?://github\.com/[^/]+/[^/]+/?$ ]]; then
    log_error "Invalid GitHub URL format"
    echo "Expected format: https://github.com/org/repo"
    exit 1
fi

# Check Git installation
log_step "Checking Git installation..."
if ! command -v git >/dev/null 2>&1; then
    log_error "Git is not installed"
    echo "Install from: https://git-scm.com/book/en/v2/Getting-Started-Installing-Git"
    exit 1
fi
GIT_VERSION=$(git --version)
log_ok "Git found: $GIT_VERSION"

# Check if already a git repository
IS_GIT_REPO=false
if [[ -d ".git" ]]; then
    IS_GIT_REPO=true
    log_step "Git repository already exists"
    
    # Check for uncommitted changes
    STATUS=$(git status --porcelain)
    if [[ -n "$STATUS" ]]; then
        log_warn "Uncommitted changes detected:"
        git status --short
        echo ""
        read -p "Commit changes? [Y/n] " -n 1 -r
        echo ""
        if [[ ! "$REPLY" =~ ^[Nn]$ ]]; then
            if [[ -z "$COMMIT_MESSAGE" ]]; then
                COMMIT_MESSAGE="chore: commit all changes before push"
            fi
            git add -A
            git commit -m "$COMMIT_MESSAGE"
            log_ok "Changes committed"
        fi
    fi
else
    log_step "Initializing Git repository..."
    git init
    log_ok "Git repository initialized"
    IS_GIT_REPO=true
fi

# Configure Git user if not set
log_step "Configuring Git user..."
CURRENT_USER=$(git config user.name 2>/dev/null || echo "")
if [[ -z "$CURRENT_USER" ]]; then
    echo ""
    read -p "Enter your GitHub username: " GIT_USER
    read -p "Enter your GitHub email: " GIT_EMAIL
    git config user.name "$GIT_USER"
    git config user.email "$GIT_EMAIL@users.noreply.github.com"
    log_ok "Git user configured"
else
    log_ok "Git user already configured: $CURRENT_USER"
fi

# Create .github directory if it doesn't exist
mkdir -p .github/workflows

log_ok "GitHub workflows directory ready"

# Set up remote
log_step "Configuring remote origin..."
CURRENT_REMOTE=$(git remote get-url origin 2>/dev/null || echo "")
if [[ -n "$CURRENT_REMOTE" ]]; then
    log_step "Current remote: $CURRENT_REMOTE"
    if [[ "$CURRENT_REMOTE" != "$REPO_URL" ]]; then
        read -p "Update remote URL to $REPO_URL? [Y/n] " -n 1 -r
        echo ""
        if [[ ! "$REPLY" =~ ^[Nn]$ ]]; then
            git remote set-url origin "$REPO_URL"
            log_ok "Remote URL updated"
        fi
    fi
else
    git remote add origin "$REPO_URL"
    log_ok "Remote origin added"
fi

# Stage all files
log_step "Staging files..."
git add -A
log_ok "Files staged"

# Check staged files
STAGED_FILES=$(git diff --cached --name-only)
if [[ -z "$STAGED_FILES" ]]; then
    log_warn "No files to commit"
else
    echo ""
    echo -e "${CYAN}Staged files:${NC}"
    echo "$STAGED_FILES" | while read -r file; do
        echo "  $file"
    done
    echo ""
    
    if [[ -z "$COMMIT_MESSAGE" ]]; then
        read -p "Enter commit message (or press Enter for default): " COMMIT_MESSAGE
    fi
    
    if [[ -z "$COMMIT_MESSAGE" ]]; then
        COMMIT_MESSAGE="feat: narrow gate initial release

- Self-hosted DNS filtering with Pi-hole FTL and Unbound
- Cross-platform support (Linux, ARM64, Windows, macOS)
- REST API for configuration and management
- Automated upstream sync for Pi-hole and Unbound
- Docker and systemd support included"
    fi
fi

# Commit
log_step "Committing changes..."
git commit -m "$COMMIT_MESSAGE"
log_ok "Changes committed"

# Push to remote
log_section "Pushing to GitHub"
log_step "Repository: $REPO_URL"
log_step "Branch: $BRANCH"

PUSH_ARGS=("push" "-u" "origin" "$BRANCH")
if [[ "$FORCE_PUSH" == true ]]; then
    PUSH_ARGS+=("--force")
    log_warn "Force push enabled"
fi

# Attempt push
PUSH_FAILED=false
if git "${PUSH_ARGS[@]}"; then
    log_ok "Successfully pushed to $REPO_URL"
else
    PUSH_FAILED=true
fi

if [[ "$PUSH_FAILED" == true ]]; then
    log_warn "Push failed. This may be because the repository doesn't exist yet."
    
    if [[ "$CREATE_REPO" == true || -n "$TOKEN" ]]; then
        log_step "Attempting to create repository on GitHub..."
        
        # Extract owner and repo name from URL
        URL_PATH="${REPO_URL#https://github.com/}"
        OWNER="${URL_PATH%%/*}"
        REPO_NAME="${URL_PATH#*/}"
        REPO_NAME="${REPO_NAME%.git}"
        
        # Create repository via GitHub API
        API_URL="https://api.github.com/user/repos"
        
        RESPONSE=$(curl -s -X POST \
            -H "Authorization: token $TOKEN" \
            -H "Accept: application/vnd.github.v3+json" \
            -H "Content-Type: application/json" \
            -d "{\"name\":\"$REPO_NAME\",\"description\":\"Self-hosted DNS filtering with Pi-hole FTL and Unbound DNS\",\"private\":false,\"has_issues\":true,\"has_wiki\":true,\"has_projects\":true}" \
            "$API_URL")
        
        if echo "$RESPONSE" | grep -q '"id"'; then
            HTML_URL=$(echo "$RESPONSE" | grep -o '"html_url":"[^"]*"' | cut -d'"' -f4)
            log_ok "Repository created: $HTML_URL"
            log_step "Retrying push..."
            git "${PUSH_ARGS[@]}" && log_ok "Push successful!" || true
        else
            log_error "Failed to create repository"
            echo "$RESPONSE"
        fi
    else
        echo ""
        log_warn "If the repository doesn't exist, create it at:"
        echo -e "  ${CYAN}https://github.com/new${NC}"
        echo ""
        echo "Then run:"
        echo -e "  ${YELLOW}git push -u origin $BRANCH${NC}"
    fi
fi

# Open in browser
if [[ "$OPEN_BROWSER" == true ]]; then
    log_step "Opening repository in browser..."
    if command -v xdg-open >/dev/null 2>&1; then
        xdg-open "$REPO_URL"
    elif command -v open >/dev/null 2>&1; then
        open "$REPO_URL"
    fi
fi

log_section "Done!"
echo ""
echo -e "${CYAN}Next steps:${NC}"
echo "  1. Visit your repository: $REPO_URL"
echo "  2. Enable GitHub Actions (if not auto-enabled)"
echo "  3. Add secrets if needed (DOCKERHUB_TOKEN, etc.)"
echo "  4. Create your first release with a git tag"
echo ""
echo -e "${CYAN}Useful commands:${NC}"
echo -e "  ${YELLOW}git tag v0.1.0 && git push origin v0.1.0${NC}  # Create release"
echo ""

exit 0
