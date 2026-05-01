Here’s a concise architecture you can turn into a diagram (C4 style). Each block is a component; arrows are main flows. [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)

***

## 1. High-level overview

**Context:**  

Internal clients → Narrow Gate (DNS + Block Page + Admin UI) → Public DNS hierarchy via Unbound. [docs.pi-hole](https://docs.pi-hole.net/guides/dns/unbound/)

**Key components:**

- NarrowGate‑DNS (core DNS engine, Pi‑hole‑FTL‑like). [docs.pi-hole](https://docs.pi-hole.net/ftldns/)
- Unbound Resolver (validating recursive resolver). [docs.pi-hole](https://docs.pi-hole.net/guides/dns/unbound/)
- NarrowGate‑Page (block page web server).  
- NarrowGate‑Admin (admin web UI + API).  
- Config/Stats Store (SQLite + config files).  
- OS/Network (Linux host, systemd, iptables/nftables).

***

## 2. Component diagram (text form)

You can model it roughly like this:

- **Internal Clients (LAN/WLAN)**  
  - Send DNS queries to NarrowGate‑DNS (UDP/TCP 53).  
  - Browser HTTP(S) traffic to sinkhole IP when domains are blocked.

- **Router / Firewall (e.g., pfSense)**  
  - DHCP advertises Narrow Gate as DNS, or forwards DNS to it.  
  - Enforces perimeter rules.

- **Narrow Gate Host (Linux / VM / Container)**  
  - **NarrowGate‑DNS service**  
    - Listens on 53/UDP+TCP (IPv4/IPv6).  
    - Consults in‑memory blocklist from Config/Stats Store.  
    - If blocked → returns sinkhole IP (NarrowGate‑Page).  
    - If allowed and cached miss → forwards to Unbound.  
    - Logs queries and results to Config/Stats Store.  

  - **Unbound Resolver**  
    - Listens on localhost:5335 (or similar). [docs.pi-hole](https://docs.pi-hole.net/guides/dns/unbound/)
    - Performs full recursion to root/TLD/authoritative servers with DNSSEC. [docs.opnsense](https://docs.opnsense.org/manual/unbound.html)
    - Returns validated answers to NarrowGate‑DNS.

  - **NarrowGate‑Page**  
    - HTTP(S) listener on sinkhole IP (80/443).  
    - Always serves the Jesus “I saw that.” HTML template for any Host/URL.  
    - Optionally exposes `http(s)://blocked.narrowgate.local` for HTTPS‑safe messaging.

  - **NarrowGate‑Admin (Web UI/API)**  
    - HTTP(S) listener on admin port (e.g., 80/443) at `/admin`.  
    - Reads stats from Config/Stats Store, renders dashboards.  
    - Writes configuration (lists, DNS settings, theme) to Config/Stats Store.  
    - Exposes JSON API for stats and config operations.

  - **Config/Stats Store**  
    - SQLite DB for query logs, aggregates (top domains, clients, etc.). [wiki.archlinux](https://wiki.archlinux.org/title/Pi-hole)
    - Filesystem for `*.txt` lists, compiled blocklist snapshots, YAML/JSON config.  

  - **System Services**  
    - systemd units for NarrowGate‑DNS, Unbound, NarrowGate‑Page, NarrowGate‑Admin. [docs.redhat](https://docs.redhat.com/en/documentation/red_hat_enterprise_linux/9/html/managing_networking_infrastructure_services/assembly_setting-up-an-unbound-dns-server_networking-infrastructure-services)
    - Firewall rules to permit DNS + admin + block page only from desired networks.

- **Public DNS Infrastructure**  
  - Root servers, TLDs, authoritative servers contacted only by Unbound. [docs.pi-hole](https://docs.pi-hole.net/guides/dns/unbound/)

***

## 3. Primary flows

1. **Normal resolution path**  
   - Client → DNS query `good.com` → NarrowGate‑DNS → cache miss → Unbound → public DNS → answer → Unbound → NarrowGate‑DNS → client. [docs.pi-hole](https://docs.pi-hole.net/ftldns/)

2. **Blocked domain path (HTTP)**  
   - Client → DNS query `bad.com` → NarrowGate‑DNS finds in blocklist → returns sinkhole IP.  
   - Browser → HTTP request to sinkhole IP → NarrowGate‑Page → returns Jesus “I saw that.” page.  

3. **Admin/config path**  
   - Admin browser → HTTPS to NarrowGate‑Admin → auth.  
   - Admin uploads `.txt` list, toggles lists, changes sinkhole IP/theme.  
   - NarrowGate‑Admin updates Config/Stats Store and signals NarrowGate‑DNS to reload lists.  

4. **Stats/API path**  
   - NarrowGate‑DNS writes query logs to SQLite and aggregates counters.  
   - NarrowGate‑Admin queries API/DB for charts and tables on dashboard. [github](https://github.com/pi-hole/web)

***

## 4. Suggested diagram layout

When you draw it (draw.io / Mermaid / Visio):

- Left: **Internal Clients** under a LAN boundary, above **Router/Firewall**.  
- Center: **Narrow Gate Host** box containing four sub‑boxes: NarrowGate‑DNS, Unbound, NarrowGate‑Page, NarrowGate‑Admin, all linked to a shared Config/Stats Store.  
- Right: **Public DNS (Root/TLD/Auth)** cloud attached only to Unbound.  

This layout will make the NarrowGate‑DNS+Unbound integration immediately recognizable to anyone familiar with Pi‑hole + Unbound diagrams. [theobjectivedad](https://www.theobjectivedad.com/pub/20230410-homelab-4/index.html)