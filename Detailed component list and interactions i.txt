Below is a detailed component breakdown for **Narrow Gate** and how they interact, modeled similar to Pi‑hole + Unbound but with your custom behavior. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)

***

## 1. Major runtime components

### 1.1 NarrowGate‑DNS (core DNS engine)

**Responsibilities**

- Listen on UDP/TCP port 53 (IPv4/IPv6) for client DNS queries, like Pi‑hole’s FTL. [pi-hole](https://pi-hole.net/blog/2017/05/01/pi-hole-3-0-is-here-featuring-our-new-ftl-engine/)
- Parse queries, perform fast blocklist/allowlist lookup, and decide whether to sinkhole or resolve upstream. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- Forward allowed queries to Unbound (or other configured resolver) on localhost (e.g., 127.0.0.1#5335). [github](https://github.com/anudeepND/pihole-unbound)
- Cache responses for performance (TTL‑respecting) and perform negative caching where appropriate. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)
- Log each query (client, domain, type, status, upstream time) to the stats store. [github](https://github.com/pi-hole/web)
- Expose a local API/socket for NarrowGate‑Admin to pull live stats and push config changes, similar to FTL’s API. [docs.pi-hole](https://docs.pi-hole.net/ftldns/)

**Key interactions**

- Reads compiled blocklist and config from Config/Stats Store at startup and on reload. [docs.pi-hole](https://docs.pi-hole.net/ftldns/configfile/)
- Performs DNS recursion via Unbound and receives validated answers. [docs.pi-hole](https://docs.pi-hole.net/guides/dns/unbound/)
- Returns sinkhole IP (mapped to NarrowGate‑Page) for blocked domains. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- Streams counters and query metrics to be consumed by the admin UI. [github](https://github.com/pi-hole/web)

***

### 1.2 Unbound Resolver

**Responsibilities**

- Act as a validating, recursive, caching resolver, running on localhost only. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)
- Talk directly to root, TLD, and authoritative DNS servers to resolve uncached domains, enforcing DNSSEC. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)
- Cache responses for typical TTLs to reduce upstream traffic and latency. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)

**Key interactions**

- Receives queries exclusively from NarrowGate‑DNS on 127.0.0.1:5335 (or similar). [github](https://github.com/anudeepND/pihole-unbound)
- Returns responses (NOERROR, NXDOMAIN, SERVFAIL) to NarrowGate‑DNS, which passes them to clients. [docs.pi-hole](https://docs.pi-hole.net/guides/dns/unbound/)
- Reads its own configuration (`unbound.conf.d/narrow-gate.conf` style) provisioned by installer and updated by NarrowGate‑Admin when upstream options change. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)

***

### 1.3 NarrowGate‑Page (block page web server)

**Responsibilities**

- Serve the **Jesus “I saw that.”** HTML page for all HTTP requests to the sinkhole IP. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- Optionally serve a named host (e.g., `blocked.narrowgate.local`) to provide an HTTPS‑valid page explaining the block, independent of each blocked domain’s certificate. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- Log HTTP hits to the block page (domain, client IP, request path) into the stats store if required.

**Key interactions**

- Binds to the configured sinkhole IP and port 80/443, which NarrowGate‑DNS returns for blocked domains. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
- Reads theme assets (image file, caption text) and template from the Config/Stats Store. [github](https://github.com/pi-hole/web)
- Can expose basic metrics (e.g., number of block page hits) via a local API consumed by NarrowGate‑Admin.

***

### 1.4 NarrowGate‑Admin (web UI + API)

**Responsibilities**

- Provide a web dashboard (similar to Pi‑hole AdminLTE/Next‑Gen) for status, stats, and configuration. [pi-hole](https://pi-hole.net/blog/2018/01/13/pi-hole-web-interface-the-next-generation/)
- Authenticate administrators and guard all configuration and log views. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)
- Render charts and tables: total queries, blocked %, top domains, top clients, recent queries, block page hits. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)
- Offer forms for managing DNS settings, blocklists/allowlists, block page theme, and system options. [well-architected-guide](https://www.well-architected-guide.com/documents/iso-iec-ieee-29148-template/)

**Key interactions**

- Reads aggregated stats and query logs from the Config/Stats Store. [discourse.pi-hole](https://discourse.pi-hole.net/t/entity-relationship-diagram-for-pihole/57901)
- Talks to NarrowGate‑DNS via an internal REST/Unix‑socket API for live metrics and to trigger reloads (e.g., after list changes), analogous to Pi‑hole’s FTL control channel. [pi-hole](https://pi-hole.net/blog/2017/05/01/pi-hole-3-0-is-here-featuring-our-new-ftl-engine/)
- Writes configuration changes (DNS upstreams, interface bindings, log retention, theme options) to configuration files/DB. [github](https://github.com/pi-hole/web)
- Triggers Unbound reconfiguration/restart when upstream recursion options change, by updating its config and calling system service management. [github](https://github.com/anudeepND/pihole-unbound)

***

### 1.5 Config/Stats Store

**Responsibilities**

- Persist:

  - Domain lists (raw `.txt` imports, external sources, enable/disable flags). [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
  - Compiled blocklist structures and metadata (domain counts, last update).  
  - DNS query logs and aggregated counts (top domains/clients, time‑series stats). [pi-hole](https://pi-hole.net/blog/2017/05/01/pi-hole-3-0-is-here-featuring-our-new-ftl-engine/)
  - System configuration (DNS settings, sinkhole IP, Unbound options, GUI settings, block page theme). [github](https://github.com/pi-hole/web)

- Provide transactional updates so config changes are atomic. [reqview](https://www.reqview.com/doc/iso-iec-ieee-29148-srs-example/)

**Implementation shape**

- SQLite DB for logs and aggregates, closely mirroring Pi‑hole’s DB approach. [discourse.pi-hole](https://discourse.pi-hole.net/t/entity-relationship-diagram-for-pihole/57901)
- YAML/JSON configuration files for system‑wide settings, versioned for migration. [well-architected-guide](https://www.well-architected-guide.com/documents/iso-iec-ieee-29148-template/)
- Directory tree for domain list imports and compiled cache snapshots, similar to Pi‑hole’s separate list storage. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)

**Key interactions**

- NarrowGate‑DNS: reads compiled blocklist and runtime config; writes query logs and stats. [pi-hole](https://pi-hole.net/blog/2017/05/01/pi-hole-3-0-is-here-featuring-our-new-ftl-engine/)
- NarrowGate‑Admin: reads/writes config and pulls stats; manages list files. [discourse.pi-hole](https://discourse.pi-hole.net/t/entity-relationship-diagram-for-pihole/57901)
- NarrowGate‑Page: reads theme/template configuration.  

***

### 1.6 System Services and OS Integration

**Responsibilities**

- systemd units (or container supervisor) for:

  - `narrowgate-dns.service`  
  - `unbound.service` (or distro default) [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)
  - `narrowgate-admin.service`  
  - `narrowgate-page.service`  

- Firewall (iptables/nftables) rules to:

  - Allow DNS from LAN subnets to NarrowGate‑DNS.  
  - Allow HTTP(S) to admin UI from trusted hosts only. [reddit](https://www.reddit.com/r/pihole/comments/eo6m7q/guide_accessing_pihole_admin_interface_securely/)
  - Allow HTTP(S) to sinkhole IP from LAN for block page.  

- Log rotation for system logs, DB backups, and software updates. [sunfounder](https://www.sunfounder.com/blogs/news/pi-hole-on-raspberry-pi-step-by-step-installation-and-configuration-guide)

**Key interactions**

- Installer scripts create units, configure dependencies (e.g., NarrowGate‑DNS `After=unbound.service`). [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)
- Admin UI may call system service management commands (or supervisor APIs) to restart components after major config changes. [crosstalksolutions](https://www.crosstalksolutions.com/the-worlds-greatest-pi-hole-and-unbound-tutorial-2023/)

***

## 2. Detailed interaction flows

### 2.1 DNS query resolution (allowed domain)

1. Client sends DNS query for `example.com` → NarrowGate‑DNS (UDP/53).  
2. NarrowGate‑DNS checks internal blocklist/allowlist:

   - If not blocked and no cache hit → forwards to Unbound at 127.0.0.1#5335. [github](https://github.com/anudeepND/pihole-unbound)

3. Unbound performs recursion to public DNS infrastructure and returns answer. [docs.pi-hole](https://docs.pi-hole.net/guides/dns/unbound/)
4. NarrowGate‑DNS stores answer in cache and logs query + result to Config/Stats Store. [pi-hole](https://pi-hole.net/blog/2017/05/01/pi-hole-3-0-is-here-featuring-our-new-ftl-engine/)
5. NarrowGate‑DNS replies to client with resolved record.  

### 2.2 DNS query (blocked domain → Jesus page)

1. Client queries `badsite.com` → NarrowGate‑DNS.  
2. NarrowGate‑DNS finds `badsite.com` in compiled blocklist (or matches wildcard). [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
3. NarrowGate‑DNS returns configured sinkhole IP (e.g., 10.0.0.50) in A/AAAA answer. [docs.pi-hole](https://docs.pi-hole.net/ftldns/configfile/)
4. Client browser connects via HTTP to 10.0.0.50.  
5. NarrowGate‑Page receives the request and returns the Jesus “I saw that.” block page HTML. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
6. NarrowGate‑Page logs hit (optional) to Config/Stats Store for UI visualization.  

### 2.3 Blocklist update flow

1. Admin logs into NarrowGate‑Admin.  
2. Admin uploads a `.txt` domain file or adds an external list URL. [en.wikipedia](https://en.wikipedia.org/wiki/Pi-hole)
3. NarrowGate‑Admin writes the file to the lists directory and records metadata in DB. [discourse.pi-hole](https://discourse.pi-hole.net/t/entity-relationship-diagram-for-pihole/57901)
4. NarrowGate‑Admin triggers a “rebuild lists” action via NarrowGate‑DNS internal API.  
5. NarrowGate‑DNS reads all enabled lists, validates domains, builds compiled in‑memory structure, and persists a snapshot. [docs.pi-hole](https://docs.pi-hole.net/ftldns/configfile/)
6. Future queries use the new lists without service restart.

### 2.4 Configuration change (DNS/Unbound)

1. Admin changes DNSSEC or upstream settings in GUI.  
2. NarrowGate‑Admin updates configuration files (e.g., Unbound config, NarrowGate‑DNS config) and writes them to disk. [github](https://github.com/anudeepND/pihole-unbound)
3. NarrowGate‑Admin restarts Unbound via service manager if required. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)
4. NarrowGate‑Admin notifies NarrowGate‑DNS to reload its configuration (interfaces, upstream address).  

### 2.5 Stats and monitoring

1. NarrowGate‑DNS continuously appends query events to DB and updates counters. [github](https://github.com/pi-hole/web)
2. NarrowGate‑Admin reads:

   - Time‑series query counts for graphs.  
   - Top domains/clients tables.  
   - Block page hit counts from NarrowGate‑Page logs.  

3. Admin dashboard renders charts in the browser using an HTTP API + React/AdminLTE‑style frontend similar to Pi‑hole’s modern UI. [pi-hole](https://pi-hole.net/blog/2018/01/13/pi-hole-web-interface-the-next-generation/)

***

## 3. Summary table of components and interactions

| Component         | Main responsibilities                                  | Primary interactions                                           |
|------------------|--------------------------------------------------------|----------------------------------------------------------------|
| NarrowGate‑DNS   | DNS interface, block/allow, caching, logging           | Clients, Unbound, Config/Stats Store, Admin API                |
| Unbound          | Recursive, validating resolver                         | NarrowGate‑DNS, public DNS servers, local config files         |
| NarrowGate‑Page  | Themed block page for sinkhole IP                      | Clients (HTTP), Config/Stats Store, Admin (theme options)      |
| NarrowGate‑Admin | Web UI, config, stats API                              | Admin browser, NarrowGate‑DNS, Config/Stats Store, Unbound     |
| Config/Stats Store | Persist lists, config, logs, aggregates              | NarrowGate‑DNS, NarrowGate‑Admin, NarrowGate‑Page              |
| System Services  | Start/stop/restart, firewall, logging                  | All services; OS-level integration and security boundaries     |

You can lift this almost 1:1 into a component + sequence diagram (C4 Container + Component views) and align terminology with your repo layout (e.g., `core-dns`, `admin-api`, `blockpage-service`, `config-db`).