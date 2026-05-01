# Narrow Gate Project Files

This directory contains all project files ready for GitHub.

## Quick Start to Push

### Windows (PowerShell)

```powershell
.\scripts\git-push.ps1 -RepoUrl "https://github.com/YOUR_ORG/narrowgate"
```

### Linux/macOS (Bash)

```bash
./scripts/git-push.sh --repo "https://github.com/YOUR_ORG/narrowgate"
```

## What Was Added

### Core Files
- `README.md` - Beautiful GitHub README with badges
- `LICENSE` - MIT License
- `Makefile` - Cross-platform build automation
- `go.mod` - Go module configuration

### GitHub Actions Workflows
- `ci.yml` - Build, test, lint for all platforms
- `release.yml` - Automated releases
- `upstream-sync.yml` - Daily upstream update PRs

### Scripts
- `git-push.ps1` / `git-push.sh` - Push to new repo
- `check-upstream.sh` - Check for upstream updates
- `install.sh` / `install.ps1` - Cross-platform install
- `build.sh` / `build.ps1` - Cross-platform build
- `sync-upstream.sh` - Sync Pi-hole/Unbound
- `build-upstream.sh` - Build upstream components
- `build-deb.sh` - Debian package builder

### GitHub Templates
- `.github/ISSUE_TEMPLATE/bug_report.md`
- `.github/ISSUE_TEMPLATE/feature_request.md`
- `.github/ISSUE_TEMPLATE/question.md`
- `.github/pull_request_template.md`
- `.github/CONTRIBUTING.md`
- `.github/SUPPORT.md`

### Configuration
- `packaging/systemd/*.service` - Systemd services (hardened)
- `packaging/config/*.conf` - Default configs with comments
- `Dockerfile` - Multi-stage Docker build
- `docker-compose.yml` - Docker Compose setup
- `.env.example` - Docker environment template
- `.gitignore` - Comprehensive gitignore

### Packaging
- `packaging/debian/postinst` - Debian post-install script
- `packaging/sudoers.d/narrowgate-update` - Sudo rules
- `packaging/polkit-1/rules.d/49-narrowgate-update.rules` - Polkit rules

## File Structure

```
narrowgate/
├── .github/
│   ├── workflows/          # CI/CD pipelines
│   ├── ISSUE_TEMPLATE/     # Bug reports, features, questions
│   ├── CONTRIBUTING.md
│   ├── pull_request_template.md
│   └── SUPPORT.md
├── packaging/
│   ├── systemd/            # Systemd service files
│   ├── config/            # Default configurations
│   ├── debian/            # Debian packaging
│   ├── sudoers.d/         # Sudo rules
│   └── polkit-1/          # Polkit rules
├── scripts/               # Build and install scripts
├── ui-php/               # PHP web interface
├── assets/                # Static assets
├── docs/                  # Documentation
├── cmd/narrowgate/        # Main application
├── Dockerfile
├── docker-compose.yml
├── Makefile
├── go.mod
├── README.md
├── CONTRIBUTING.md
├── LICENSE
└── VERSION
```

## After Pushing

1. Enable GitHub Actions in your repository
2. Add secrets if needed:
   - `DOCKERHUB_TOKEN` (for Docker Hub pushes)
3. Create first release:
   ```bash
   git tag v0.1.0
   git push origin v0.1.0
   ```
