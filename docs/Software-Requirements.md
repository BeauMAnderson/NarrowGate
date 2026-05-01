Below is a detailed Software Requirements Specification (SRS) for **The Narrow Gate**, structured along ISO/IEC/IEEE‑29148 guidance. [reqview](https://www.reqview.com/doc/iso-iec-ieee-29148-templates/)

***

## 1. Introduction

### 1.1 Purpose

This SRS defines the functional and non‑functional requirements for The Narrow Gate, a DNS sinkhole and recursive resolver platform inspired by Pi‑hole and Unbound but with a themed block response and text‑file driven blocklists. It is intended for architects, developers, testers, and administrators responsible for designing, implementing, and operating the system. [well-architected-guide](https://www.well-architected-guide.com/documents/iso-iec-ieee-29148-template/)

### 1.2 Scope

The Narrow Gate is a self‑hosted software system providing:

- Network‑wide DNS‑level blocking of domains using imported `.txt` lists and GUI‑managed rules. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)
- Integration with an Unbound‑like recursive resolver for privacy‑preserving DNS resolution. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)
- A web‑based admin interface for status, statistics, and configuration similar to Pi‑hole’s Admin Web Interface. [raspberrypi](https://www.raspberrypi.com/tutorials/running-pi-hole-on-a-raspberry-pi/)
- A themed block page using an image of Jesus and the caption “I saw that.” for blocked HTTP traffic via a sinkhole IP. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

The SRS does not cover detailed implementation design, CI/CD pipelines, or organizational processes. It can be used as the basis for design, test plans, and user documentation. [reqview](https://www.reqview.com/doc/iso-iec-ieee-29148-srs-example/)

### 1.3 Definitions, acronyms, abbreviations

- DNS: Domain Name System.  
- Recursive resolver: Validating, caching resolver such as Unbound. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)
- Sinkhole: DNS server returning controlled IPs (e.g., local web server) instead of real IP addresses for blocked domains. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- GUI: Graphical User Interface.  
- SRS: Software Requirements Specification. [drkasbokar](https://drkasbokar.com/wp-content/uploads/2024/09/29148-2018-ISOIECIEEE.pdf)
- Client: Device on the network using The Narrow Gate for DNS queries.

### 1.4 References

- Pi‑hole overview and documentation. [pi-hole](https://pi-hole.net)
- Pi‑hole web admin dashboard source. [github](https://github.com/pi-hole/web)
- Unbound documentation (general, OPNsense, RHEL examples). [wiki.alpinelinux](https://wiki.alpinelinux.org/wiki/Setting_up_unbound_DNS_server)
- ISO/IEC/IEEE‑29148 SRS templates and examples. [reqview](https://www.reqview.com/doc/iso-iec-ieee-29148-templates/)

### 1.5 Overview

The remainder of this SRS describes system context, user roles, functional requirements grouped by feature, and non‑functional requirements such as performance, usability, security, and portability. [well-architected-guide](https://www.well-architected-guide.com/documents/iso-iec-ieee-29148-template/)

***

## 2. Overall Description

### 2.1 Product perspective

The Narrow Gate is a standalone server‑side application that can run:

- Directly on Linux (Debian/Ubuntu, Rocky/RHEL, Alpine‑style) similarly to common Pi‑hole setups. [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)
- In Docker as a container or compose stack, similar to containerized Pi‑hole deployments. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)

It consists of:

- **DNS engine**: Process analogous to Pi‑hole’s FTL that handles queries, applies blocklists and forwards to upstream resolver. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- **Recursive resolver**: Unbound (or equivalent) configured as a validating, caching resolver. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)
- **Admin web interface**: A web dashboard based on an AdminLTE‑style pattern for configuration and statistics. [raspberrypi](https://www.raspberrypi.com/tutorials/running-pi-hole-on-a-raspberry-pi/)
- **Block page web server**: Lightweight HTTP(S) server serving the themed block page at the sinkhole IP. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

The system interacts with routers, firewalls, and client devices by acting as their configured DNS server. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

### 2.2 Product functions (high‑level)

At a high level, The Narrow Gate provides:

- DNS resolution for client devices with local caching and optional DNSSEC validation. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)
- Domain blocking based on text‑file lists and GUI rules, returning a sinkhole IP for blocked domains. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- A themed web page in response to blocked domains accessed over HTTP. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- Real‑time and historical DNS statistics and logs via the admin interface and API. [github](https://github.com/pi-hole/web)
- Simple installation and configuration comparable to Pi‑hole + Unbound combined. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)

### 2.3 User characteristics

- **Network Administrator / Power User**:  
  - Comfortable with Linux CLI, networking, and DNS concepts, similar to users installing Pi‑hole or Unbound. [wiki.alpinelinux](https://wiki.alpinelinux.org/wiki/Setting_up_unbound_DNS_server)
  - Uses the GUI and CLI to manage blocklists, DNS settings, and updates.  

- **Internal End User**:  
  - Non‑technical user whose devices use The Narrow Gate as DNS.  
  - Sees no UI except when a domain is blocked, in which case the Jesus block page is shown.  

- **Security / Compliance Auditor** (optional role):  
  - Reads logs and statistics to monitor blocked requests and policy enforcement, via GUI or exported logs. [github](https://github.com/pi-hole/web)

### 2.4 Constraints, assumptions, dependencies

**Constraints**

- Linux is the primary host OS; Windows/macOS support is indirect via containers or VMs. [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)
- DNS listens on typical ports (53 UDP/TCP), which may require firewall and router configuration.  
- HTTPS block pages cannot impersonate arbitrary domains without MITM; browser certificate errors for blocked HTTPS domains are acceptable. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**Assumptions**

- Network administrator can configure router/DHCP to point clients’ DNS to The Narrow Gate. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)
- Clients are primarily in private IP ranges; external exposure of DNS is optional and discouraged without proper ACLs. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)
- Administrators manage content and legal implications of using religious imagery internally.

**Dependencies**

- Unbound or equivalent recursive resolver package available for target OS. [wiki.alpinelinux](https://wiki.alpinelinux.org/wiki/Setting_up_unbound_DNS_server)
- Web server and runtime (e.g., Python/Go + reverse proxy) packages available for target distributions. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)
- Systemd or compatible init system to manage services in most deployments. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)

***

## 3. Specific Requirements

### 3.1 Functional Requirements

#### 3.1.1 DNS Resolution (F‑DNS)

**F‑DNS‑1**: The system shall provide a DNS server that listens on configurable IPv4 and IPv6 interfaces on port 53 UDP/TCP by default. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)

**F‑DNS‑2**: The DNS server shall support recursion, using Unbound or equivalent as the upstream resolver. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)

**F‑DNS‑3**: The DNS server shall cache responses for the TTL provided by upstream resolvers to reduce latency and upstream load. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)

**F‑DNS‑4**: The DNS server shall support optionally enabling DNSSEC validation through its upstream recursive resolver. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)

**F‑DNS‑5**: The system shall handle queries for A, AAAA, CNAME, MX, TXT and other common record types, at least matching Pi‑hole’s capabilities. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**Inputs:** DNS queries from clients.  
**Processing:** Evaluate blocklists, cache, and upstream resolution.  
**Outputs:** DNS responses with appropriate answer sections and response codes.

#### 3.1.2 Blocklist Management (F‑BL)

**F‑BL‑1**: The system shall allow administrators to import `.txt` files containing one domain per line for blocklists via GUI and CLI. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

**F‑BL‑2**: The system shall allow administrators to configure external blocklist URLs retrieved via HTTP(S) at scheduled intervals, similar to Pi‑hole’s gravity mechanism. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)

**F‑BL‑3**: The system shall validate imported lists, ignoring comments (lines starting with `#`) and blank lines, and log any invalid domain syntax. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**F‑BL‑4**: The system shall compile all enabled lists into an optimized internal representation (e.g., hash tables or trees) for fast lookup. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**F‑BL‑5**: The system shall support wildcard blocking (e.g., `*.example.com`) and apply these rules to all subdomains. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**F‑BL‑6**: The system shall support an allowlist that overrides blocklist entries for specific domains. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**F‑BL‑7**: The system shall provide GUI views of lists including metadata such as source, last update time, and domain counts. [github](https://github.com/pi-hole/web)

#### 3.1.3 Block Page and Sinkhole Response (F‑BP)

**F‑BP‑1**: For domains determined to be blocked, the DNS server shall return a configurable sinkhole IP address instead of the real IP. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**F‑BP‑2**: The system shall run an HTTP(S) server bound to the sinkhole IP address to serve the block page. [raspberrypi](https://www.raspberrypi.com/tutorials/running-pi-hole-on-a-raspberry-pi/)

**F‑BP‑3**: The block page shall contain an image of Jesus and the caption text “I saw that.” as the default theme. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**F‑BP‑4**: The system shall allow administrators to change the block page caption text and image via the GUI without code modification.  

**F‑BP‑5**: When a client requests a blocked domain over HTTP, the block page server shall respond with a simple HTML document containing the themed content and basic styling. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

**F‑BP‑6**: For blocked HTTPS domains, the system shall still respond with the sinkhole IP, acknowledging that browser certificate errors may occur, and optionally link to a dedicated informational host (e.g., `blocked.narrowgate.local`) where the block page can be viewed. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

#### 3.1.4 Admin Web Interface (F‑GUI)

**F‑GUI‑1**: The system shall provide a web‑based admin interface over HTTP(S) exposing status, statistics, and configuration. [raspberrypi](https://www.raspberrypi.com/tutorials/running-pi-hole-on-a-raspberry-pi/)

**F‑GUI‑2**: The admin interface shall require authentication (username/password or password‑only) to access any configuration or query log information. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)

**F‑GUI‑3**: The dashboard shall display at least: current DNS status, Unbound status, query totals, blocked totals, percentage blocked, and top clients/domains. [raspberrypi](https://www.raspberrypi.com/tutorials/running-pi-hole-on-a-raspberry-pi/)

**F‑GUI‑4**: The interface shall provide a query log showing recent DNS queries with columns for timestamp, client, domain, status (allowed/blocked), and response result. [github](https://github.com/pi-hole/web)

**F‑GUI‑5**: The interface shall provide configuration pages for DNS settings (upstream servers, DNSSEC toggle, listening interfaces). [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)

**F‑GUI‑6**: The interface shall provide configuration pages for managing blocklists and allowlists, including file uploads, URL configuration, enabling/disabling lists, and manual domain entries. [github](https://github.com/pi-hole/web)

**F‑GUI‑7**: The interface shall provide configuration for block page theme (image, caption), sinkhole IP, and HTTP(S) options.  

**F‑GUI‑8**: The interface shall support configuration backup and restore for all lists and settings (export/import file). [well-architected-guide](https://www.well-architected-guide.com/documents/iso-iec-ieee-29148-template/)

#### 3.1.5 Logging and Statistics (F‑LOG)

**F‑LOG‑1**: The system shall log each DNS query with timestamp, client IP, queried domain, query type, and result (allowed/blocked and upstream result). [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

**F‑LOG‑2**: The system shall aggregate logs into summary statistics (total queries, blocked queries, top domains, top clients, etc.) for display in the GUI. [github](https://github.com/pi-hole/web)

**F‑LOG‑3**: The system shall store logs and summary data in a persistent database (e.g., SQLite) with configurable retention periods. [github](https://github.com/pi-hole/web)

**F‑LOG‑4**: The system shall provide an HTTP API endpoint that returns key statistics in JSON for use with external dashboards (e.g., Grafana). [github](https://github.com/pi-hole/web)

**F‑LOG‑5**: The system shall support at least one privacy mode analogous to Pi‑hole anonymous logging (no client IPs stored) configurable in the GUI. [raspberrypi](https://www.raspberrypi.com/tutorials/running-pi-hole-on-a-raspberry-pi/)

#### 3.1.6 Installation and Configuration (F‑INST)

**F‑INST‑1**: The system shall provide an automated installer script for Debian/Ubuntu‑based systems that installs required packages, configures Unbound, configures The Narrow Gate services, and sets a default admin password similar to Pi‑hole’s guided installer. [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)

**F‑INST‑2**: The system shall provide installation documentation and/or scripts for RHEL/Rocky and Alpine‑like distributions, leveraging distribution package managers. [docs.rockylinux](https://docs.rockylinux.org/10/guides/dns/unbound_recursive_dns/)

**F‑INST‑3**: The system shall provide a Docker image and example `docker-compose.yml` for container deployment, including configuration volumes for data persistence. [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)

**F‑INST‑4**: The installer shall configure and enable systemd services for the DNS engine, Unbound, and admin interface on compatible systems. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)

**F‑INST‑5**: After installation, the system shall display or record the admin GUI URL and initial password in a clear and secure manner, similar to Pi‑hole installer output. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)

#### 3.1.7 Security and Access Control (F‑SEC)

**F‑SEC‑1**: The admin interface shall require authentication and shall lock access after a configurable number of failed login attempts within a time window.  

**F‑SEC‑2**: The system shall support HTTPS for the admin interface using either a self‑signed certificate or administrator‑provided certificate. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

**F‑SEC‑3**: The system shall support limiting DNS service to specific source subnets via ACLs, similar to Unbound access‑control. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)

**F‑SEC‑4**: The system shall not expose the admin interface to the public internet by default; if bound to all interfaces, the documentation shall explicitly warn administrators to use firewalls or reverse proxies for protection. [reddit](https://www.reddit.com/r/pihole/comments/eo6m7q/guide_accessing_pihole_admin_interface_securely/)

**F‑SEC‑5**: The system shall provide an option to anonymize or obfuscate client IPs in logs for privacy compliance. [raspberrypi](https://www.raspberrypi.com/tutorials/running-pi-hole-on-a-raspberry-pi/)

***

### 3.2 Non‑Functional Requirements

#### 3.2.1 Performance (NF‑PERF)

**NF‑PERF‑1**: On modest hardware equivalent to devices used commonly for Pi‑hole (e.g., Raspberry Pi or small x86 server), The Narrow Gate shall handle at least 1,000 DNS queries per second with an average processing latency below 10 ms under normal conditions. [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)

**NF‑PERF‑2**: The DNS engine shall use in‑memory data structures for blocklist evaluation so that the overhead per lookup remains effectively constant with respect to list size. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**NF‑PERF‑3**: The admin interface shall load the main dashboard within 2 seconds under typical LAN conditions with recent browser versions. [raspberrypi](https://www.raspberrypi.com/tutorials/running-pi-hole-on-a-raspberry-pi/)

#### 3.2.2 Reliability and Availability (NF‑REL)

**NF‑REL‑1**: All core services (DNS engine, Unbound, admin web, block page server) shall be configured with automatic restart on failure via systemd or equivalent container supervisor. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)

**NF‑REL‑2**: Configuration changes made via the GUI shall be committed atomically to avoid corrupted settings during partial writes or crashes.  

**NF‑REL‑3**: The system shall tolerate transient upstream DNS errors; DNS engine shall return appropriate error codes and log failures without crashing. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)

#### 3.2.3 Usability (NF‑USE)

**NF‑USE‑1**: The admin interface shall use a responsive web design so that it is usable on desktop and mobile browsers, similar to the Pi‑hole dashboard. [raspberrypi](https://www.raspberrypi.com/tutorials/running-pi-hole-on-a-raspberry-pi/)

**NF‑USE‑2**: Key status and metrics (DNS engine health, Unbound health, query totals, blocked percentage) shall be visible on the landing dashboard without navigation. [github](https://github.com/pi-hole/web)

**NF‑USE‑3**: Error messages related to installation, blocklist import, and configuration shall be descriptive and suggest corrective actions. [discourse.pi-hole](https://discourse.pi-hole.net/t/pihole-is-functional-but-cannot-access-admin-web-interface/25716)

#### 3.2.4 Maintainability and Support (NF‑MAIN)

**NF‑MAIN‑1**: The system shall be modular so that the DNS engine, recursive resolver configuration, and admin interface can be updated with minimal coupling.  

**NF‑MAIN‑2**: Configuration shall be stored in human‑readable files (e.g., YAML/JSON) to permit manual editing by advanced administrators when necessary.  

**NF‑MAIN‑3**: The project shall provide versioned release notes and migration guidance for upgrades that change configuration formats or database schemas. [reqview](https://www.reqview.com/doc/iso-iec-ieee-29148-srs-example/)

#### 3.2.5 Portability and Compatibility (NF‑PORT)

**NF‑PORT‑1**: The system shall support common Linux distributions used for Pi‑hole and Unbound deployments, including Debian/Ubuntu, RHEL/Rocky, and Alpine‑style systems. [docs.rockylinux](https://docs.rockylinux.org/10/guides/dns/unbound_recursive_dns/)

**NF‑PORT‑2**: The Docker image shall be built for at least amd64 and arm64 architectures. [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)

**NF‑PORT‑3**: The system shall be compatible with typical home and small‑business router setups where DNS is provided either directly by the appliance or by a separate firewall (e.g., pfSense/OPNsense), requiring only DNS IP configuration changes. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

#### 3.2.6 Security and Privacy (NF‑SEC‑N)

**NF‑SEC‑N‑1**: By default, the system shall not transmit telemetry or usage statistics to external servers. [canva](https://www.canva.com/docs/srs-document/)

**NF‑SEC‑N‑2**: Log retention and anonymization options shall be clearly documented and accessible in the GUI.  

**NF‑SEC‑N‑3**: Default configuration shall restrict Unbound to listen on localhost and accept queries only from the DNS engine to prevent unauthorized use from external networks. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)

***

## 4. External Interface Requirements

### 4.1 User interfaces

- Web admin dashboard accessible via `http(s)://<server-ip>/admin` or similar path, consistent with Pi‑hole conventions. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)
- Block page accessible via the sinkhole IP when blocked domains are resolved and accessed over HTTP. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

### 4.2 Hardware interfaces

- Network interface(s) used by the host OS; no direct hardware control beyond typical Linux network stack requirements. [docs.pi-hole](https://docs.pi-hole.net/main/prerequisites/)

### 4.3 Software interfaces

- Interaction with Unbound or similar resolver via localhost DNS queries, configured by unbound.conf. [wiki.alpinelinux](https://wiki.alpinelinux.org/wiki/Setting_up_unbound_DNS_server)
- Integration with systemd or service manager for start/stop/status commands. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)
- Optional integration with external logging/monitoring tools via stats API or log file export. [github](https://github.com/pi-hole/web)

### 4.4 Communications interfaces

- DNS: UDP/TCP port 53; support for IPv4 and IPv6. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)
- HTTP(S): Configurable admin port (default 80/443) and block page port, accessible on LAN. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

***

## 5. Other Requirements

### 5.1 Legal, ethical, and content

- Administrators are responsible for ensuring the themed content (Jesus image and “I saw that.” caption) complies with organizational culture and applicable policies.  
- The system shall allow replacing the default image and caption to accommodate alternative themes or secular environments.

### 5.2 Documentation

- The project shall provide installation guides, quick start instructions, and admin guides similar in depth to Pi‑hole and Unbound tutorials. [wiki.alpinelinux](https://wiki.alpinelinux.org/wiki/Setting_up_unbound_DNS_server)
- Documentation shall include example network topologies and DNS configuration instructions for common setups. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)

***

If you’d like, the next step can be turning this into a Markdown SRS file skeleton you can drop directly into a repo (with IDs like F‑DNS‑1 etc. pre‑tagged for traceability).