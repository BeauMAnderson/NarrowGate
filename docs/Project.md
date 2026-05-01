Here is a full SDLC-style document set for **Narrow Gate** project, tailored to a Pi-hole/DNSSEC-style deployment.

> **Acknowledgment:** Narrow Gate is a fork of [Pi-hole](https://github.com/pi-hole/pi-hole) that extends the original project with built-in DNSSEC validation. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

***

## 1. Vision and Scope

**Project name:** Narrow Gate

**Vision:** Provide a drop‑in, Pi‑hole‑compatible DNS sinkhole that combines Unbound‑style recursive DNS with text‑file domain list imports and a themed block response: a Jesus image with the caption “I saw that.” instead of a generic NXDOMAIN or blank block page. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

**Scope (in):** [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

- DNS sinkhole service running on Linux (bare metal, VM, or container), installable as easily as Pi‑hole or Unbound. [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)
- Local recursive resolver (via bundled Unbound or compatible integration) for privacy‑respecting DNS. [oneuptime](https://oneuptime.com/blog/post/2026-01-15-setup-unbound-recursive-dns-ubuntu/view)
- Import of `.txt` domain lists (one domain per line) using Pi‑hole‑like semantics (blocklists, allowlists, custom lists). [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- Web GUI (AdminLTE‑style) for: [github](https://github.com/pi-hole/web)
  - Status (FTL‑like engine health, upstream resolver health, query rate).  
  - Statistics (top domains, top clients, block percentages, query logs).  
  - Blocked domain management (add/remove domains, import lists).  
- Themed HTTP/HTTPS response service that, when a blocked domain is queried by an internal client, returns an HTML page showing an image of Jesus with the text “I saw that.” instead of the original content (for HTTP) or a themed block page on a dedicated block hostname. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**Scope (out):**  

- Full DHCP server implementation (can integrate with external DHCP, like Pi‑hole does optionally). [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- VPN server features (may be supported via external tools like WireGuard/OpenVPN). [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- Non‑Linux OS installers (Windows/macOS) beyond “run in a VM or container.” [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)

**Primary stakeholders:**  

- Network administrator (you) – installs, maintains, and configures lists, DNS and UI.
- Internal users – receive filtered DNS and themed block page.  
- Security/compliance – may use logs for auditing blocked domain attempts. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

**Success criteria:**  

- Installation process on Debian/Ubuntu, RHEL/Rocky, and Docker is no more complex than Pi‑hole’s automated installer. [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)
- Handles at least the same scale as Pi‑hole/FTLDNS on equivalent hardware. [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)
- Domain list import from `.txt` works reliably with feedback on errors. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- GUI clearly shows status, statistics, and current block configuration similar to Pi‑hole’s dashboard. [pi-hole](https://pi-hole.net)

***

## 2. System Requirements Specification (SRS)

### 2.1 Functional requirements

**FR‑1: DNS sinkhole service**

- The system shall run a DNS server that listens on configurable interfaces (IPv4/IPv6) and ports (default 53).  
- The DNS server shall check every query against in‑memory blocklists built from `.txt` inputs and GUI configuration. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- For non‑blocked domains, the DNS server shall forward/resolve using an Unbound‑like recursive resolver, supporting DNSSEC if enabled. [docs.rockylinux](https://docs.rockylinux.org/10/guides/dns/unbound_recursive_dns/)
- For blocked domains, the DNS server shall return an A/AAAA record pointing to the Narrow Gate block web service (e.g., 10.10.10.10), similar to Pi‑hole’s sinkhole behavior. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**FR‑2: Recursive DNS/Unbound integration**

- The system shall either: [oneuptime](https://oneuptime.com/blog/post/2026-01-15-setup-unbound-recursive-dns-ubuntu/view)
  - Install and configure Unbound as a recursive caching resolver; or  
  - Support configuration to point to an existing Unbound instance.  
- The system shall provide a default Unbound configuration that enables DNSSEC validation and safe caching, aligned with common Unbound best practices. [docs.rockylinux](https://docs.rockylinux.org/10/guides/dns/unbound_recursive_dns/)

**FR‑3: Domain list management**

- The system shall support importing `.txt` files of domains, one per line, for blocklists and allowlists (e.g., `/opt/narrow-gate/lists/`). [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- The system shall support scheduled updates of external HTTP(S) blocklists similar to Pi‑hole’s gravity mechanism. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- The GUI shall provide: [github](https://github.com/pi-hole/web)
  - Upload button to import `.txt` files.  
  - Validation (skip comments, detect malformed lines, show counts of added domains).  
  - List management (enable/disable list, delete list, view sample of domains).  

**FR‑4: Themed block response (“I saw that.”)**

- The system shall host a small HTTP(S) web server that serves a static or templated HTML page showing an image of Jesus with the caption “I saw that.” when accessed via the sinkhole IP. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- The web server shall present a generic block page, not the original requested site content, for blocked domains served on HTTP. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- For HTTPS domains, the system shall at minimum present the block page on a dedicated block host (e.g., `blocked.narrowgate.local`) reachable via HTTP/HTTPS, while DNS still returns an address that results in a browser error for the original HTTPS hostname, acknowledging certificate limitations without full MITM. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**FR‑5: Web GUI (Admin interface)**

- The system shall provide a web interface comparable to Pi‑hole’s AdminLTE dashboard for: [pi-hole](https://pi-hole.net)
  - Real‑time query rate graph.  
  - Percent blocked, total queries, total blocked, number of clients.  
  - Top allowed/blocked domains and top clients.  
  - Query log (with filters for client, domain, status).  
  - Upstream resolver and system status indicators.  
- The GUI shall expose configuration for: [github](https://github.com/pi-hole/web)
  - DNS upstream settings (Unbound, other resolvers).  
  - Block/allowlists and `.txt` imports.  
  - Themed page options (enable/disable Jesus theme, change caption text).  
  - Authentication (local account, optional single admin account).  

**FR‑6: Installation and compatibility**

- The installer shall support at least Debian/Ubuntu‑based and RHEL/Rocky‑based Linux distributions, similar to Pi‑hole’s supported environments. [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)
- The project shall provide a Docker image with an entrypoint that configures and runs DNS, Unbound (optional), and GUI in one container or a compose stack. [core-electronics.com](https://core-electronics.com.au/guides/pi-hole-raspberry-pi/)
- The installer shall automatically detect and integrate with systemd (create services for DNS core, Unbound, and web GUI). [oneuptime](https://oneuptime.com/blog/post/2026-01-15-setup-unbound-recursive-dns-ubuntu/view)

**FR‑7: Logging and statistics**

- The system shall log DNS queries with timestamp, client IP, domain, result (allowed/blocked), and upstream response time. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)
- The system shall store short‑term statistics in an embedded database (e.g., SQLite) and optionally longer‑term stats if disk space allows. [github](https://github.com/pi-hole/web)
- The system shall provide an API endpoint for stats similar to Pi‑hole’s API for integration with external dashboards (Grafana, etc.). [pi-hole](https://pi-hole.net)

**FR‑8: Security and access control**

- The GUI shall require authentication (at least a single admin password) before accessing configuration or query logs. [github](https://github.com/pi-hole/web)
- The system shall support TLS for the admin GUI via either self‑signed certificates or user‑provided certificates.  
- The DNS service shall optionally restrict queries to specific source subnets (e.g., RFC1918 ranges). [docs.rockylinux](https://docs.rockylinux.org/10/guides/dns/unbound_recursive_dns/)

***

### 2.2 Non‑functional requirements

**NFR‑1: Performance**

- Handle at least 1,000 DNS queries per second on modest x86_64 hardware comparable to Pi‑hole’s FTL capabilities. [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)
- DNS response latency for cached entries should remain under 5 ms in typical LAN conditions. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

**NFR‑2: Reliability and availability**

- All daemon services must be managed by systemd or an equivalent init, with automatic restart on failure. [oneuptime](https://oneuptime.com/blog/post/2026-01-15-setup-unbound-recursive-dns-ubuntu/view)
- The system shall support configuration backup/restore of lists and settings via export/import in the GUI. [github](https://github.com/pi-hole/web)

**NFR‑3: Portability**

- Same codebase should run on x86_64, armv7, armv8 (aarch64), and similar to how Pi‑hole ships prebuilt binaries. [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)
- The Docker image shall be multi‑arch (amd64/arm64). [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)

**NFR‑4: Usability**

- GUI shall be responsive and usable on mobile devices, like Pi‑hole’s AdminLTE dashboard. [github](https://github.com/pi-hole/web)
- Core status information should be visible in one dashboard (DNS status, resolver status, query rate, percent blocked).  

**NFR‑5: Compliance and privacy**

- The system shall not send telemetry or usage analytics externally by default (opt‑in only).  
- DNS logs shall be configurable for retention period and anonymization of client IPs when required. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

***

## 3. High‑Level Architecture

### 3.1 Component overview

- **Core DNS engine (NarrowGate‑DNS):**  
  - Custom service analogous to `pihole-FTL`: handles queries, blocklist lookups, and forwards to Unbound/upstreams. [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)
- **Recursive resolver (Unbound):**  
  - Validating, caching recursive resolver configured to accept requests from NarrowGate‑DNS only. [docs.rockylinux](https://docs.rockylinux.org/10/guides/dns/unbound_recursive_dns/)
- **Web GUI (NarrowGate‑Admin):**  
  - Web app built with a framework (Flask/FastAPI + templated AdminLTE, or Node/React) presenting dashboards, stats, and configuration. [pi-hole](https://pi-hole.net)
- **Block page web server (NarrowGate‑Page):**  
  - Lightweight HTTP(S) server (nginx, Caddy, or embedded) serving the Jesus “I saw that.” HTML template.  
- **Persistence layer:**  
  - SQLite or similar DB for query logs and long‑term stats. [github](https://github.com/pi-hole/web)
  - Filesystem storage for domain list `.txt` imports and compiled blocklist cache.  

**Logical flow example:** [oneuptime](https://oneuptime.com/blog/post/2026-01-15-setup-unbound-recursive-dns-ubuntu/view)

1. Client requests `badexample.com`.  
2. NarrowGate‑DNS receives query and checks compiled blocklists.  
3. If blocked, NarrowGate‑DNS returns sinkhole IP (e.g., `10.10.10.10`).  
4. Client HTTP request to `10.10.10.10` hits NarrowGate‑Page, which returns the Jesus block page.  
5. Queries and outcomes are logged and aggregated for GUI.

***

## 4. Technology Stack and Design Decisions

- **Language (Core DNS):** C or Rust for high performance and low latency, similar to Pi‑hole’s FTL in C. [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)
- **Language (GUI/API):** Python (FastAPI/Flask) or Go‑based web service for rapid development and easy system integration. [github](https://github.com/pi-hole/web)
- **UI framework:** AdminLTE or similar Bootstrap‑based dashboard template for fast Pi‑hole‑like interface. [github](https://github.com/pi-hole/web)
- **Resolver:** Unbound, configured per OS best‑practice docs (separate config directory, systemd unit). [docs.rockylinux](https://docs.rockylinux.org/10/guides/dns/unbound_recursive_dns/)
- **Web server:** Embedded (e.g., uvicorn/gunicorn) or nginx/Caddy fronting the GUI and block page, with reverse proxy and TLS. [reddit](https://www.reddit.com/r/pihole/comments/eo6m7q/guide_accessing_pihole_admin_interface_securely/)
- **Packaging:**  
  - Debian/RPM packages or installer scripts that configure repos and dependencies.  
  - Dockerfile and docker‑compose for containerized deployments. [core-electronics.com](https://core-electronics.com.au/guides/pi-hole-raspberry-pi/)

Design choices emphasize maximum **compatibility** with Pi‑hole’s deployment patterns while introducing the themed block page and text‑file import focus. [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)

***

## 5. Detailed Requirements by Feature

### 5.1 DNS core and blocklists

- Implement in‑memory radix tree or hash table for blocklist lookup to maintain constant‑time domain checks. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- Support wildcard domains (`*.example.com`) via suffix matching and store them separately for efficient evaluation. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- Provide CLI utilities (`narrowgate-cli`) for: [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)
  - Reloading blocklists without restart.  
  - Querying current status (queries per second, cache size, uptime).  
  - Exporting logs or configuration snapshots.

### 5.2 GUI dashboards

**Dashboard widgets (minimum):** [pi-hole](https://pi-hole.net)

| Widget                      | Description                                                    |
|-----------------------------|----------------------------------------------------------------|
| Status card                 | DNS engine status, Unbound status, block page status.         |
| Query total & blocked%      | Total queries, blocked count, percentage blocked.             |
| Real‑time query rate graph  | Queries per minute/hour.                                      |
| Top domains (allowed/blocked) | Top 10 per category with counts.                           |
| Top clients                 | Top 10 clients by request volume.                             |
| Recent blocked queries      | Last 20 blocked domains with client IP and timestamp.         |

Configuration pages:

- **DNS settings:** Upstreams (Unbound, others), DNSSEC toggle, EDNS options. [oneuptime](https://oneuptime.com/blog/post/2026-01-15-setup-unbound-recursive-dns-ubuntu/view)
- **Lists:** Local `.txt` imports, external URLs, enable/disable flags, refresh schedule. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- **Block page:** Theme (Jesus “I saw that.” on/off), image file path override, caption override.  
- **System:** Backup/restore, log retention, GUI password change.

***

## 6. Installation and Deployment Plan

### 6.1 Supported targets

- Debian/Ubuntu server (20.04+), Raspberry Pi OS and other ARM boards (Armbian etc.). [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)
- Rocky Linux / RHEL 8+. [docs.rockylinux](https://docs.rockylinux.org/10/guides/dns/unbound_recursive_dns/)
- Docker (amd64/arm64). [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)

### 6.2 Installer behavior

- Detect OS and package manager, install dependencies (Unbound, web server, language runtime, DB libs). [oneuptime](https://oneuptime.com/blog/post/2026-01-15-setup-unbound-recursive-dns-ubuntu/view)
- Configure Unbound with recommended recursive config and local interface binding (localhost, custom port like 5335). [oneuptime](https://oneuptime.com/blog/post/2026-01-15-setup-unbound-recursive-dns-ubuntu/view)
- Set NarrowGate‑DNS as systemd service listening on port 53, forwarding to Unbound. [docs.rockylinux](https://docs.rockylinux.org/10/guides/dns/unbound_recursive_dns/)
- Configure NarrowGate‑Admin and NarrowGate‑Page under a single service or two services behind a reverse proxy.  
- Generate self‑signed certs by default for HTTPS; allow user‑provided certs.  

For Docker: provide `docker-compose.yml` with services for DNS+Unbound and GUI, plus bind mounts for configuration. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

***

## 7. Testing Strategy

### 7.1 Test levels

- **Unit tests:**  
  - Blocklist parser, domain matching (exact and wildcard).  
  - DNS query handler behavior for allowed/blocked.  
  - GUI handlers for list upload and validation.  
- **Integration tests:**  
  - DNS → Unbound flow with DNSSEC enabled. [docs.rockylinux](https://docs.rockylinux.org/10/guides/dns/unbound_recursive_dns/)
  - DNS → Block page web server for blocked domains.  
  - GUI → DB → DNS engine (changing config reflects in runtime).  
- **System tests:**  
  - End‑to‑end tests where clients resolve domains through The Narrow Gate and receive expected responses.  
  - Performance tests under load (synthetic query traffic).  
- **Security tests:**  
  - Confirm GUI authentication, CSRF protection, and TLS setup.  
  - Port scanning and confirming no unexpected services exposed.

### 7.2 Acceptance criteria

- Installer completes without error on supported distributions and Docker and results in a working DNS resolver with blocklists. [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)
- Blocking a test domain (`test.blocked.local`) results in the Jesus “I saw that.” block page for HTTP access.  
- GUI shows statistics consistent with observed traffic patterns and logs. [pi-hole](https://pi-hole.net)

***

## 8. Maintenance and Operations

- Provide CLI and GUI tools for log rotation and pruning of long‑term stats.  
- Document best practices for integration with home/enterprise networks (router DNS settings, pfSense configuration, VPN etc.). [core-electronics.com](https://core-electronics.com.au/guides/pi-hole-raspberry-pi/)
- Include a migration path for Pi‑hole users: import existing Pi‑hole blocklists (URLs and local lists) into Narrow Gate’s format. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

***

## 9. Roadmap (Future Enhancements)

- Multi‑tenant support (separate policy per VLAN/subnet).  
- Per‑client policies (different blocklists for different groups).  
- External auth (LDAP/AD) for GUI, keeping in mind your AD environment.
- Native metrics exporter for Prometheus/Grafana instead of just an API. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

This SDLC set should give you enough structure to start designing repo layout, installer scripts, and a PoC core service that you can drop into your existing Linux and Docker infrastructure.