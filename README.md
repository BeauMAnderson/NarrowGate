<!---
 _   _                     _ _         ____            _
| \ | | ___ _   _ _ __ ___| (_)_______|  _ \ ___ _ __ | |_
|  \| |/ _ \ | | | '__/ __| | |_  / _ \ | |)/ _ \ '_ \| __|
| |\  |  __/ |_| | | | (__| | |/ /  __/ |  \  __/ | | | |_
|_| \_|\___|\__,_|_|  \___|_|_/___\___|_|   \___|_| |_|\__|

Narrow Gate - A Fork of Pi-hole with DNSSEC Validation Built In
--->

<div align="center">

# Narrow Gate

### A Self-Hosted DNS Filtering Fork of Pi-hole with DNSSEC Validation Built In

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](https://opensource.org/licenses/MIT)
[![Go Version](https://img.shields.io/badge/Go-1.21+-00ADD8.svg?style=flat&logo=go)](https://golang.org/)
[![Platforms](https://img.shields.io/badge/Platforms-Linux%20%7C%20ARM64%20%7C%20Windows%20%7C%20macOS-pink.svg?style=flat)](#)
[![Docker](https://img.shields.io/badge/Docker-Ready-2496ED.svg?style=flat&logo=docker)](https://www.docker.com/)
[![Upstream Sync](https://img.shields.io/badge/Upstream%20Sync-Automated-green.svg?style=flat)](#)

*A lightweight, self-hosted DNS filtering solution that extends Pi-hole with built-in DNSSEC validation — no external upstream required.*

[Features](#-features) • [Quick Start](#-quick-start) • [Installation](#-installation) • [Documentation](#-documentation) • [Contributing](#-contributing)

</div>

---

## 🙏 Special Thanks

**This project is a fork of [Pi-hole](https://github.com/pi-hole/pi-hole)** — the incredible open-source network-wide ad blocker that has protected countless networks worldwide.

We extend our deepest gratitude to the Pi-hole team and community for creating such an amazing foundation. This project builds upon their work to add enhanced DNS validation capabilities.

Additionally, this project utilizes the [Unbound](https://nlnetlabs.nl/unbound/) DNS resolver from [NLnet Labs](https://nlnetlabs.nl/) for DNSSEC validation — a critical component that ensures DNS response authenticity.

---

## 🌟 Features

<table>
<tr>

<td width="33%" valign="top">

#### 🔒 Network-Wide Blocking
Block ads, trackers, and malicious domains across your entire network with a single DNS configuration.

</td>
<td width="33%" valign="top">

#### 🔐 Built-In DNSSEC
DNSSEC validation is built directly into Narrow Gate — no external validating resolver needed.

</td>
<td width="33%" valign="top">

#### 🌐 Cross-Platform
Runs seamlessly on Linux (x64/ARM64), Windows, macOS, and Docker — one codebase, everywhere.

</td>

</tr>
<tr>

<td width="33%" valign="top">

#### 🔧 Full REST API
Configure block lists, manage settings, and monitor statistics through a comprehensive token-authenticated API.

</td>
<td width="33%" valign="top">

#### 📊 Query Logging
Built-in SQLite database with statistics dashboard showing queries, top clients, and response codes.

</td>
<td width="33%" valign="top">

#### 🔄 Auto-Updates
Automated daily checks for upstream (Pi-hole) updates with PR creation workflow.

</td>

</tr>
</table>

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         Narrow Gate                              │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌─────────────┐    ┌─────────────┐    ┌──────────────────┐    │
│  │   Web UI    │    │  REST API   │    │   DNS Proxy      │    │
│  │   (PHP)     │    │    (Go)     │    │     (Go)        │    │
│  │  :9080      │    │   :8080     │    │     :53         │    │
│  └──────┬──────┘    └──────┬──────┘    └────────┬─────────┘    │
│         │                  │                     │               │
│         └──────────────────┼─────────────────────┘               │
│                            │                                     │
│  ┌─────────────────────────┴─────────────────────────────────┐ │
│  │                      Go Service                            │ │
│  └─────────────────────────┬─────────────────────────────────┘ │
│                            │                                   │
│         ┌──────────────────┼──────────────────┐               │
│         │                  │                  │               │
│  ┌──────▼──────┐    ┌──────▼──────┐    ┌──────▼──────┐       │
│  │   Narrow   │◄───│   Narrow    │◄───│  Upstream    │       │
│  │   Gate     │    │  DNS Cache  │    │    DNS       │       │
│  │   FTL      │    │  (DNSSEC)   │    │  (Resolver)  │       │
│  │    :53     │    │   :5335     │    │  (Root/Cache)│       │
│  └─────────────┘    └─────────────┘    └─────────────┘       │
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │              SQLite (Query Logging & Stats)               │  │
│  └──────────────────────────────────────────────────────────┘  │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### How It Works

1. **Client queries** are sent to **Narrow Gate FTL** (port :53)
2. **Narrow Gate** checks against configured **block lists**
3. **Blocked domains** return NULL/IP response
4. **Allowed queries** are forwarded to **Narrow Gate DNS Cache** (port :5335)
5. **DNSSEC validation** is performed on responses
6. **Validated results** are cached and returned to clients

---

## 🚀 Quick Start

### 🐧 Linux / 🪶 Ubuntu / 🍎 Debian

```bash
# One-line installation
curl -fsSL https://raw.githubusercontent.com/YOUR_ORG/narrowgate/main/scripts/install.sh | bash -s -- --repo https://github.com/YOUR_ORG/narrowgate --yes
```

### 🪟 Windows

```powershell
# PowerShell (Run as Administrator)
.\scripts\install.ps1
```

### 🐳 Docker

```bash
git clone https://github.com/YOUR_ORG/narrowgate.git
cd narrowgate
docker compose up --build

# Access at http://localhost:8080
```

---

## 📦 Installation

### System Requirements

| Component | Minimum | Recommended |
|-----------|---------|-------------|
| CPU | 1 core | 2+ cores |
| RAM | 512 MB | 1 GB+ |
| Disk | 2 GB | 10 GB+ |
| OS | Debian 12, Ubuntu 22.04+, Windows 10+ | Any Linux/Windows/macOS |

### Linux (Full Installation)

```bash
# Clone the repository
git clone https://github.com/YOUR_ORG/narrowgate.git
cd narrowgate

# Run the installer
./scripts/install.sh --repo https://github.com/YOUR_ORG/narrowgate --yes

# Services will start automatically
```

### From Source

```bash
# Prerequisites
go install golang.org/dl/go1.21@latest
go1.21 download

# Build
make build

# Run
./build/narrowgate
```

### Docker (Recommended for Testing)

```bash
docker compose up -d
```

---

## ⚙️ Configuration

### Environment Variables

Create `/etc/narrowgate/narrowgate.env` or set environment variables:

```bash
# Server Configuration
NARROWGATE_HTTP_ADDR=:80              # HTTP listen address
NARROWGATE_HTTPS_ADDR=:443           # HTTPS (requires TLS certs)
NARROWGATE_TLS_CERT=/etc/narrowgate/tls/server.crt
NARROWGATE_TLS_KEY=/etc/narrowgate/tls/server.key

# DNS Configuration
NARROWGATE_DNS_ADDR=:53              # DNS listener (empty to disable)
NARROWGATE_UPSTREAM_DNS=127.0.0.1:5335  # DNS cache upstream

# Paths
NARROWGATE_LISTS_DIR=/opt/narrowgate/lists
NARROWGATE_ASSETS_DIR=/opt/narrowgate/assets

# Database
NARROWGATE_DB_ENABLED=true
NARROWGATE_DB_PATH=/etc/pihole/pihole-FTL.db
```

### Configuration Files

| File | Purpose |
|------|---------|
| `/etc/narrowgate/narrowgate.env` |Main environment config |
| `/etc/narrowgate/narrowgate-dns.conf` | DNS cache configuration |
| `/etc/pihole/pihole.toml` | FTL configuration |
| `/etc/narrowgate/blockpage.json` | Block page customization |

---

## 🔌 REST API

All API endpoints require authentication via `X-NarrowGate-Token` header or Bearer token.

### Endpoints

```http
GET  /api/status                # Service status
GET  /api/config                # Current configuration
POST /api/config/dns           # Update DNS cache config
POST /api/config/ftl           # Update FTL config
GET  /api/stats                 # Query statistics
GET  /api/lists                 # List block lists
POST /api/lists/upload          # Upload block list
POST /api/lists/toggle          # Enable/disable list
POST /api/lists/delete         # Delete block list
GET  /api/blockpage             # Get block page config
POST /api/blockpage             # Update block page config
GET  /api/updates/check         # Check for updates
POST /api/updates/apply        # Apply updates
```

### Example Usage

```bash
# Check service status
curl -H "X-NarrowGate-Token: your-token" http://localhost:8080/api/status

# Upload block list
curl -X POST -H "X-NarrowGate-Token: your-token" \
  -F "file=@blocklist.txt" \
  http://localhost:8080/api/lists/upload
```

---

## 🛠️ Management

### Service Commands (Linux)

```bash
# Check status
systemctl status narrowgate

# Restart services
systemctl restart narrowgate
systemctl restart narrowgate-dns

# View logs
journalctl -u narrowgate -f
journalctl -u narrowgate-dns -f
```

### Makefile Targets

```bash
make help              # Show all targets
make build            # Build for current platform
make build-all        # Build for all platforms
make test             # Run tests
make test-coverage    # Tests with coverage
make lint             # Run linter
make fmt              # Format code
make docker           # Build Docker image
make clean            # Clean build artifacts
```

---

## 🔄 Upstream Synchronization

Narrow Gate stays up-to-date with the latest Pi-hole developments through automated workflows.

### Automated Updates

A daily GitHub Actions workflow (2:00 AM UTC) checks for updates and creates PRs:

- **pi-hole** (core DNS blocking)
- **FTL** (DNS resolver)
- **web** (web interface)
- **docker-pi-hole** (Docker integration)

### Manual Sync

```bash
# Check for updates
./scripts/check-upstream.sh --dry-run

# Sync all upstream repos
./scripts/check-upstream.sh

# Build updated components
./scripts/build-upstream.sh --stage ./build/upstream-stage
```

---

## 📊 Statistics Dashboard

Access query statistics via API:

```bash
curl -H "X-NarrowGate-Token: your-token" http://localhost:8080/api/stats
```

Response:
```json
{
  "total": 15420,
  "last24h": 832,
  "topClients": [
    {"key": "192.168.1.100", "count": 2340},
    {"key": "192.168.1.101", "count": 1890}
  ],
  "topRcodes": [
    {"key": "0 (NOERROR)", "count": 14200},
    {"key": "0 (NXDOMAIN)", "count": 1220}
  ]
}
```

---

## 🔒 Security

- **DNSSEC Validation**: Built-in cryptographic verification of DNS responses
- **API Authentication**: Token-based with constant-time comparison
- **TLS Support**: HTTPS with custom or auto-generated certificates
- **Systemd Hardening**: Namespace isolation, capability dropping, restricted syscalls
- **SQLite WAL**: Safe concurrent access with atomic writes
- **Non-root Execution**: Services run as dedicated users

---

## 🐛 Troubleshooting

### DNS Not Resolving

```bash
# Check if FTL is running
systemctl status pihole-ftl

# Check DNS cache
systemctl status narrowgate-dns

# Verify ports
ss -tulpn | grep :53
```

### API Returns 401

```bash
# Verify API token
cat /etc/narrowgate/api.token

# Check token file permissions
ls -la /etc/narrowgate/api.token
```

### Docker Issues

```bash
# Rebuild from scratch
docker compose down -v
docker compose build --no-cache
docker compose up -d
```

---

## 📚 Documentation

- [Main README](README.md) — Full documentation
- [CONTRIBUTING.md](CONTRIBUTING.md) — Contribution guidelines
- [docs/](docs/) — Additional documentation

---

## 🤝 Contributing

Contributions are welcome! Please read our [Contributing Guidelines](CONTRIBUTING.md) before submitting PRs.

```bash
# Fork and clone
git clone https://github.com/YOUR_USERNAME/narrowgate.git
cd narrowgate

# Create feature branch
git checkout -b feature/amazing-feature

# Make changes and commit
git add .
git commit -m "feat: add amazing feature"

# Push and create PR
git push origin feature/amazing-feature
```

---

## 📄 License

This project is licensed under the **MIT License** — see [LICENSE](LICENSE) for details.

---

## 🙏 Acknowledgments

<div align="center">

**Narrow Gate is made possible by these amazing projects:**

[![Pi-hole](https://img.shields.io/badge/Pi--hole-Network--wide%20Ad%20Blocking-00A300?style=flat&logo=raspberry-pi)](https://pi-hole.net/)
*The foundation of this project — a powerful network-wide ad blocker*

[![Unbound](https://img.shields.io/badge/Unbound-DNSSEC%20Resolver-0066CC?style=flat)](https://nlnetlabs.nl/unbound/)
*From NLnet Labs — providing rock-solid DNSSEC validation*

[![SQLite](https://img.shields.io/badge/SQLite-Embedded%20Database-003B57?style=flat&logo=sqlite)](https://sqlite.org/)
*The world's most deployed database*

</div>

---

<div align="center">

**Forked from Pi-hole · Extended with DNSSEC · Built for the Community**

*If this project helps you, please consider giving it a ⭐*

</div>
