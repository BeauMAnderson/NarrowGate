// Package main provides the Narrow Gate DNS filtering service.
//
// Narrow Gate is a self-hosted DNS filtering solution combining:
//   - Pi-hole FTL for DNS-level ad and tracker blocking
//   - Unbound DNS resolver as upstream
//   - REST API for configuration management
//   - SQLite-based query logging
//
// Usage:
//
//	narrowgate [flags]
//
// Environment Variables:
//
//	NARROWGATE_HTTP_ADDR       HTTP server listen address (default: :8080)
//	NARROWGATE_HTTPS_ADDR      HTTPS server listen address
//	NARROWGATE_TLS_CERT        TLS certificate path
//	NARROWGATE_TLS_KEY         TLS key path
//	NARROWGATE_PHP_UI_ADDR     PHP web UI address (default: 127.0.0.1:9080)
//	NARROWGATE_API_TOKEN_FILE  API token file path
//	NARROWGATE_LISTS_DIR       Block lists directory
//	NARROWGATE_ASSETS_DIR      Static assets directory
//	NARROWGATE_REPO_URL        Git repository URL for updates
//	NARROWGATE_DNS_ADDR        DNS listener address (empty to disable)
//	NARROWGATE_UPSTREAM_DNS    Upstream DNS server
//	NARROWGATE_DB_PATH         SQLite database path
//	NARROWGATE_DB_ENABLED      Enable database logging
//	NARROWGATE_DB_BUSY_TIMEOUT_MS  SQLite busy timeout
//	NARROWGATE_DNS_TIMEOUT_MS  DNS query timeout
//	NARROWGATE_UPSTREAM_FILE   Upstream versions file path
package main

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/http/httputil"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	_ "github.com/mattn/go-sqlite3"
)

// Version information (set at build time via ldflags)
var (
	version   = "0.1.0"
	commit    = "dev"
	buildTime = "unknown"
)

// config holds all configuration for the Narrow Gate service.
type config struct {
	httpAddr     string // HTTP server listen address
	httpsAddr    string // HTTPS server listen address
	tlsCert      string // TLS certificate file path
	tlsKey       string // TLS key file path
	phpUIAddr    string // PHP web UI backend address
	apiTokenFile string // API token file path
	listsDir     string // Block lists directory
	blockCfgPath string // Block page config file path
	assetsDir    string // Static assets directory
	repoURL      string // Git repository URL for updates
	dnsAddr      string // DNS listener address
	upstreamDNS  string // Upstream DNS server address
	upstreamFile string // Upstream versions JSON file path
	dbPath       string // SQLite database path
	dbEnabled    bool   // Enable database query logging
	dbBusy       time.Duration // SQLite busy timeout
	dnsTimeout   time.Duration // DNS query timeout
}

// logEntry represents a DNS query log entry.
type logEntry struct {
	ts       time.Time // Timestamp
	proto    string    // Protocol (udp/tcp)
	clientIP string    // Client IP address
	bytesIn  int       // Bytes received
	bytesOut int       // Bytes sent
	rcode    int       // DNS response code
}

// dbLogger handles asynchronous database logging of DNS queries.
type dbLogger struct {
	ch chan logEntry // Channel for log entries
}

// newDBLogger creates a new database logger with the given configuration.
// Returns nil if database logging is disabled or if database cannot be opened.
func newDBLogger(enabled bool, path string, busyTimeout time.Duration) (*dbLogger, error) {
	if !enabled {
		return nil, errors.New("database logging disabled")
	}
	if path == "" {
		return nil, errors.New("empty database path")
	}

	// Open database with shared cache and read-write-create mode
	dsn := "file:" + path + "?cache=shared&mode=rwc"
	db, err := sql.Open("sqlite3", dsn)
	if err != nil {
		return nil, fmt.Errorf("failed to open database: %w", err)
	}

	// Verify connection with timeout
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	if err := db.PingContext(ctx); err != nil {
		_ = db.Close()
		return nil, fmt.Errorf("failed to ping database: %w", err)
	}

	// Configure SQLite pragmas for better concurrency
	if _, err := db.Exec(fmt.Sprintf("PRAGMA busy_timeout = %d", int(busyTimeout.Milliseconds()))); err != nil {
		log.Printf("warning: failed to set busy_timeout: %v", err)
	}
	if _, err := db.Exec("PRAGMA journal_mode = WAL"); err != nil {
		log.Printf("warning: failed to set journal_mode: %v", err)
	}

	// Create schema if not exists
	schema := `
	CREATE TABLE IF NOT EXISTS narrowgate_queries (
		id INTEGER PRIMARY KEY AUTOINCREMENT,
		ts INTEGER NOT NULL,
		proto TEXT NOT NULL,
		client_ip TEXT NOT NULL,
		bytes_in INTEGER NOT NULL,
		bytes_out INTEGER NOT NULL,
		rcode INTEGER NOT NULL
	);
	CREATE INDEX IF NOT EXISTS idx_narrowgate_queries_ts ON narrowgate_queries(ts);
	CREATE INDEX IF NOT EXISTS idx_narrowgate_queries_client ON narrowgate_queries(client_ip);
	`
	if _, err := db.Exec(schema); err != nil {
		log.Printf("warning: failed to create schema: %v", err)
	}

	// Create buffered logger
	logger := &dbLogger{ch: make(chan logEntry, 1000)}

	// Start background writer goroutine
	go func() {
		defer db.Close()

		// Prepare insert statement
		stmt, err := db.Prepare(`
			INSERT INTO narrowgate_queries (ts, proto, client_ip, bytes_in, bytes_out, rcode)
			VALUES (?, ?, ?, ?, ?, ?)
		`)
		if err != nil {
			log.Printf("db logging disabled: failed to prepare statement: %v", err)
			return
		}
		defer stmt.Close()

		// Process log entries
		for entry := range logger.ch {
			_, err := stmt.Exec(
				entry.ts.Unix(),
				entry.proto,
				entry.clientIP,
				entry.bytesIn,
				entry.bytesOut,
				entry.rcode,
			)
			if err != nil {
				log.Printf("failed to log query: %v", err)
			}
		}
	}()

	return logger, nil
}

// log sends a log entry to the database logger.
// If the channel is full, the entry is dropped to prevent blocking.
func (d *dbLogger) log(e logEntry) {
	select {
	case d.ch <- e:
	default:
		// Channel full, drop entry
	}
}

// main is the entry point for the Narrow Gate service.
func main() {
	// Load configuration from environment
	cfg := loadConfig()

	// Read API token
	apiToken := strings.TrimSpace(readFile(cfg.apiTokenFile))

	// Initialize database logger
	dbLog, err := newDBLogger(cfg.dbEnabled, cfg.dbPath, cfg.dbBusy)
	if err != nil {
		log.Printf("database logging disabled: %v", err)
	}

	// Create HTTP router
	mux := http.NewServeMux()

	// Root handler - redirect to admin UI
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/" {
			http.NotFound(w, r)
			return
		}
		http.Redirect(w, r, "/admin/", http.StatusFound)
	})

	// Health check endpoint
	mux.HandleFunc("/healthz", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte("ok\n"))
	})

	// Version endpoint
	mux.HandleFunc("/version", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		_, _ = fmt.Fprintf(w, "version=%s\ncommit=%s\nbuildTime=%s\n", version, commit, buildTime)
	})

	// Upstream versions JSON
	mux.HandleFunc("/upstream", func(w http.ResponseWriter, _ *http.Request) {
		f, err := os.Open(cfg.upstreamFile)
		if err != nil {
			http.Error(w, "upstream versions not found", http.StatusNotFound)
			return
		}
		defer f.Close()
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
		_, _ = io.Copy(w, f)
	})

	// Static assets
	mux.Handle("/assets/", http.StripPrefix("/assets/", http.FileServer(http.Dir(cfg.assetsDir))))

	// Block page handler
	mux.HandleFunc("/blocked", blockPageHandler(cfg))

	// PHP UI proxy
	mux.Handle("/admin/", phpUIProxy(cfg.phpUIAddr))

	// API routes with authentication
	mux.HandleFunc("/api/status", withAPIToken(apiToken, func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, statusResponse(cfg))
	}))
	mux.HandleFunc("/api/config", withAPIToken(apiToken, configHandler))
	mux.HandleFunc("/api/config/unbound", withAPIToken(apiToken, unboundConfigHandler))
	mux.HandleFunc("/api/config/ftl", withAPIToken(apiToken, ftlConfigHandler))
	mux.HandleFunc("/api/stats", withAPIToken(apiToken, func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, statsResponse(cfg.dbPath))
	}))
	mux.HandleFunc("/api/lists", withAPIToken(apiToken, listsHandler))
	mux.HandleFunc("/api/lists/upload", withAPIToken(apiToken, listUploadHandler))
	mux.HandleFunc("/api/lists/toggle", withAPIToken(apiToken, listToggleHandler))
	mux.HandleFunc("/api/lists/delete", withAPIToken(apiToken, listDeleteHandler))
	mux.HandleFunc("/api/blockpage", withAPIToken(apiToken, blockPageConfigHandler))
	mux.HandleFunc("/api/updates/check", withAPIToken(apiToken, func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, updateCheck(cfg))
	}))
	mux.HandleFunc("/api/updates/apply", withAPIToken(apiToken, updateApplyHandler))

	// Configure HTTP servers
	httpServer := &http.Server{
		Addr:              cfg.httpAddr,
		Handler:           mux,
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       30 * time.Second,
		WriteTimeout:      30 * time.Second,
		IdleTimeout:       120 * time.Second,
	}

	errCh := make(chan error, 3)

	// Start HTTP server if configured
	if cfg.httpAddr != "" {
		go func() {
			log.Printf("narrowgate http listening on %s", cfg.httpAddr)
			errCh <- httpServer.ListenAndServe()
		}()
	}

	// Start HTTPS server if configured with TLS
	if cfg.httpsAddr != "" && fileExists(cfg.tlsCert) && fileExists(cfg.tlsKey) {
		httpsServer := &http.Server{
			Addr:              cfg.httpsAddr,
			Handler:           mux,
			ReadHeaderTimeout: 5 * time.Second,
			ReadTimeout:       30 * time.Second,
			WriteTimeout:      30 * time.Second,
			IdleTimeout:       120 * time.Second,
		}
		go func() {
			log.Printf("narrowgate https listening on %s", cfg.httpsAddr)
			errCh <- httpsServer.ListenAndServeTLS(cfg.tlsCert, cfg.tlsKey)
		}()
	} else if cfg.httpsAddr != "" {
		log.Printf("narrowgate https disabled (missing cert/key)")
	}

	// Start DNS proxy if configured
	if cfg.dnsAddr != "" && cfg.dnsAddr != "disabled" && cfg.dnsAddr != "off" {
		go func() {
			log.Printf("narrowgate dns (udp) listening on %s -> %s", cfg.dnsAddr, cfg.upstreamDNS)
			errCh <- serveUDP(cfg.dnsAddr, cfg.upstreamDNS, cfg.dnsTimeout, dbLog)
		}()
		go func() {
			log.Printf("narrowgate dns (tcp) listening on %s -> %s", cfg.dnsAddr, cfg.upstreamDNS)
			errCh <- serveTCP(cfg.dnsAddr, cfg.upstreamDNS, cfg.dnsTimeout, dbLog)
		}()
	} else {
		log.Printf("narrowgate dns listener disabled (FTL primary on :53)")
	}

	// Block until shutdown
	log.Fatal(<-errCh)
}

// serveUDP handles UDP DNS proxy requests.
func serveUDP(listenAddr, upstreamAddr string, timeout time.Duration, db *dbLogger) error {
	laddr, err := net.ResolveUDPAddr("udp", listenAddr)
	if err != nil {
		return fmt.Errorf("failed to resolve listen address: %w", err)
	}
	uaddr, err := net.ResolveUDPAddr("udp", upstreamAddr)
	if err != nil {
		return fmt.Errorf("failed to resolve upstream address: %w", err)
	}

	conn, err := net.ListenUDP("udp", laddr)
	if err != nil {
		return fmt.Errorf("failed to listen on UDP: %w", err)
	}
	defer conn.Close()

	buf := make([]byte, 65535)
	for {
		n, clientAddr, err := conn.ReadFromUDP(buf)
		if err != nil {
			return fmt.Errorf("failed to read from UDP: %w", err)
		}

		// Copy data for goroutine
		data := make([]byte, n)
		copy(data, buf[:n])

		go func(payload []byte, client *net.UDPAddr) {
			handleDNSPayload(conn, client, payload, uaddr, timeout, db)
		}(data, clientAddr)
	}
}

// handleDNSPayload processes a single DNS query.
func handleDNSPayload(conn *net.UDPConn, client *net.UDPAddr, payload []byte, uaddr *net.UDPAddr, timeout time.Duration, db *dbLogger) {
	upConn, err := net.DialUDP("udp", nil, uaddr)
	if err != nil {
		return
	}
	defer upConn.Close()

	_ = upConn.SetDeadline(time.Now().Add(timeout))

	if _, err := upConn.Write(payload); err != nil {
		return
	}

	resp := make([]byte, 65535)
	rn, _, err := upConn.ReadFromUDP(resp)
	if err != nil {
		return
	}

	if _, err := conn.WriteToUDP(resp[:rn], client); err != nil {
		return
	}

	if db != nil {
		db.log(logEntry{
			ts:       time.Now().UTC(),
			proto:    "udp",
			clientIP: client.IP.String(),
			bytesIn:  len(payload),
			bytesOut: rn,
			rcode:    rcode(resp[:rn]),
		})
	}
}

// serveTCP handles TCP DNS proxy connections.
func serveTCP(listenAddr, upstreamAddr string, timeout time.Duration, db *dbLogger) error {
	ln, err := net.Listen("tcp", listenAddr)
	if err != nil {
		return fmt.Errorf("failed to listen on TCP: %w", err)
	}
	defer ln.Close()

	for {
		conn, err := ln.Accept()
		if err != nil {
			return fmt.Errorf("failed to accept connection: %w", err)
		}
		go handleTCP(conn, upstreamAddr, timeout, db)
	}
}

// handleTCP proxies a TCP DNS connection.
func handleTCP(client net.Conn, upstreamAddr string, timeout time.Duration, db *dbLogger) {
	defer client.Close()

	up, err := net.DialTimeout("tcp", upstreamAddr, timeout)
	if err != nil {
		return
	}
	defer up.Close()

	_ = client.SetDeadline(time.Now().Add(timeout))
	_ = up.SetDeadline(time.Now().Add(timeout))

	inDone := make(chan int64, 1)
	outDone := make(chan int64, 1)

	go func() {
		n, _ := io.Copy(up, client)
		inDone <- n
	}()
	go func() {
		n, _ := io.Copy(client, up)
		outDone <- n
	}()

	in := <-inDone
	out := <-outDone

	if db != nil {
		host, _, _ := net.SplitHostPort(client.RemoteAddr().String())
		db.log(logEntry{
			ts:       time.Now().UTC(),
			proto:    "tcp",
			clientIP: host,
			bytesIn:  int(in),
			bytesOut: int(out),
			rcode:    -1,
		})
	}
}

// serviceState represents the status of a system service.
type serviceState struct {
	Name     string `json:"name"`
	Active   string `json:"active"`
	Enabled  string `json:"enabled"`
	Endpoint string `json:"endpoint,omitempty"`
}

// statusResponse returns the current status of all services.
func statusResponse(cfg config) map[string]any {
	return map[string]any{
		"services": []serviceState{
			systemctlState("pihole-ftl", "udp/tcp :53"),
			systemctlState("unbound-narrowgate", "127.0.0.1:5335"),
			systemctlState("narrowgate", cfg.httpAddr),
			systemctlState("narrowgate-php-ui", cfg.phpUIAddr),
		},
		"time": time.Now().UTC().Format(time.RFC3339),
	}
}

// systemctlState queries systemd for service status.
func systemctlState(name, endpoint string) serviceState {
	active := strings.TrimSpace(string(execCommandOutput("systemctl", "is-active", name)))
	enabled := strings.TrimSpace(string(execCommandOutput("systemctl", "is-enabled", name)))
	if active == "" {
		active = "unknown"
	}
	if enabled == "" {
		enabled = "unknown"
	}
	return serviceState{Name: name, Active: active, Enabled: enabled, Endpoint: endpoint}
}

// configHandler handles GET /api/config requests.
func configHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	cfg := loadConfig()
	writeJSON(w, configResponse(cfg))
}

// configResponse returns the current configuration.
func configResponse(cfg config) map[string]any {
	return map[string]any{
		"unbound":   readFile("/etc/narrowgate/unbound.conf"),
		"ftl":       readFile("/etc/pihole/pihole.toml"),
		"blockpage": readFile(cfg.blockCfgPath),
		"listsDir":  cfg.listsDir,
	}
}

// unboundConfigHandler handles POST /api/config/unbound requests.
func unboundConfigHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	body, _ := io.ReadAll(r.Body)
	if err := writeFileAtomic("/etc/narrowgate/unbound.conf", body); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	if err := execCommand("systemctl", "restart", "unbound-narrowgate"); err != nil {
		log.Printf("warning: failed to restart unbound: %v", err)
	}
	writeJSON(w, map[string]any{"ok": true})
}

// ftlConfigHandler handles POST /api/config/ftl requests.
func ftlConfigHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	body, _ := io.ReadAll(r.Body)
	if err := writeFileAtomic("/etc/pihole/pihole.toml", body); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	if err := execCommand("systemctl", "restart", "pihole-ftl"); err != nil {
		log.Printf("warning: failed to restart pihole-ftl: %v", err)
	}
	writeJSON(w, map[string]any{"ok": true})
}

// statsResp represents DNS query statistics.
type statsResp struct {
	Total    int64            `json:"total"`
	Last24h  int64            `json:"last24h"`
	TopIPs   []map[string]any `json:"topClients"`
	TopCodes []map[string]any `json:"topRcodes"`
}

// statsResponse queries and returns DNS statistics from the database.
func statsResponse(dbPath string) statsResp {
	if dbPath == "" {
		return statsResp{}
	}

	db, err := sql.Open("sqlite3", "file:"+dbPath+"?cache=shared&mode=ro")
	if err != nil {
		return statsResp{}
	}
	defer db.Close()

	now := time.Now().Unix()
	var total, last24 int64

	_ = db.QueryRow("SELECT COUNT(*) FROM narrowgate_queries").Scan(&total)
	_ = db.QueryRow("SELECT COUNT(*) FROM narrowgate_queries WHERE ts >= ?", now-86400).Scan(&last24)

	topIPs := queryTop(db, "SELECT client_ip, COUNT(*) as c FROM narrowgate_queries GROUP BY client_ip ORDER BY c DESC LIMIT 10")
	topCodes := queryTop(db, "SELECT rcode, COUNT(*) as c FROM narrowgate_queries GROUP BY rcode ORDER BY c DESC LIMIT 10")

	return statsResp{Total: total, Last24h: last24, TopIPs: topIPs, TopCodes: topCodes}
}

// queryTop executes a query and returns top results.
func queryTop(db *sql.DB, q string) []map[string]any {
	rows, err := db.Query(q)
	if err != nil {
		return nil
	}
	defer rows.Close()

	var res []map[string]any
	for rows.Next() {
		var k any
		var c int64
		if err := rows.Scan(&k, &c); err == nil {
			res = append(res, map[string]any{"key": fmt.Sprint(k), "count": c})
		}
	}
	return res
}

// listEntry represents a block list entry.
type listEntry struct {
	Name      string `json:"name"`
	Enabled   bool   `json:"enabled"`
	UpdatedAt int64  `json:"updatedAt"`
}

// listsHandler handles list management requests.
func listsHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	cfg := loadConfig()
	writeJSON(w, listGet(cfg.listsDir))
}

// listGet returns all block list entries.
func listGet(dir string) []listEntry {
	_ = os.MkdirAll(dir, 0755)
	data := readFile(listMetaPath(dir))
	if data == "" {
		return []listEntry{}
	}
	var entries []listEntry
	_ = json.Unmarshal([]byte(data), &entries)
	return entries
}

// listMetaPath returns the path to the list metadata file.
func listMetaPath(dir string) string {
	return filepath.Join(dir, "lists.json")
}

// listSave saves list entries to disk.
func listSave(dir string, entries []listEntry) error {
	_ = os.MkdirAll(dir, 0755)
	b, _ := json.MarshalIndent(entries, "", "  ")
	return writeFileAtomic(listMetaPath(dir), b)
}

// listUploadHandler handles block list uploads.
func listUploadHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	cfg := loadConfig()
	if err := listUpload(cfg.listsDir, r); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	writeJSON(w, map[string]any{"ok": true})
}

// listUpload handles uploading a block list file.
func listUpload(dir string, r *http.Request) error {
	if err := r.ParseMultipartForm(10 << 20); err != nil {
		return fmt.Errorf("failed to parse multipart form: %w", err)
	}

	file, header, err := r.FormFile("file")
	if err != nil {
		return fmt.Errorf("failed to get uploaded file: %w", err)
	}
	defer file.Close()

	name := r.FormValue("name")
	if name == "" {
		name = header.Filename
	}
	name = filepath.Base(name)
	if name == "" {
		return errors.New("invalid file name")
	}

	_ = os.MkdirAll(dir, 0755)
	dst := filepath.Join(dir, name)

	out, err := os.Create(dst)
	if err != nil {
		return fmt.Errorf("failed to create file: %w", err)
	}
	defer out.Close()

	if _, err := io.Copy(out, file); err != nil {
		return fmt.Errorf("failed to write file: %w", err)
	}

	entries := listGet(dir)
	updated := false
	for i := range entries {
		if entries[i].Name == name {
			entries[i].UpdatedAt = time.Now().Unix()
			entries[i].Enabled = true
			updated = true
		}
	}
	if !updated {
		entries = append(entries, listEntry{Name: name, Enabled: true, UpdatedAt: time.Now().Unix()})
	}
	return listSave(dir, entries)
}

// listToggleHandler handles list enable/disable requests.
func listToggleHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}

	var payload struct {
		Name    string `json:"name"`
		Enabled bool   `json:"enabled"`
	}
	if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
		http.Error(w, "invalid json", http.StatusBadRequest)
		return
	}

	cfg := loadConfig()
	if err := listToggle(cfg.listsDir, payload.Name, payload.Enabled); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	writeJSON(w, map[string]any{"ok": true})
}

// listToggle enables or disables a block list.
func listToggle(dir, name string, enabled bool) error {
	entries := listGet(dir)
	for i := range entries {
		if entries[i].Name == name {
			entries[i].Enabled = enabled
			entries[i].UpdatedAt = time.Now().Unix()
			return listSave(dir, entries)
		}
	}
	return errors.New("list not found")
}

// listDeleteHandler handles list deletion requests.
func listDeleteHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}

	var payload struct {
		Name string `json:"name"`
	}
	if err := json.NewDecoder(r.Body).Decode(&payload); err != nil {
		http.Error(w, "invalid json", http.StatusBadRequest)
		return
	}

	cfg := loadConfig()
	if err := listDelete(cfg.listsDir, payload.Name); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	writeJSON(w, map[string]any{"ok": true})
}

// listDelete removes a block list.
func listDelete(dir, name string) error {
	entries := listGet(dir)
	var out []listEntry
	found := false
	for _, e := range entries {
		if e.Name == name {
			found = true
			continue
		}
		out = append(out, e)
	}
	if !found {
		return errors.New("list not found")
	}
	_ = os.Remove(filepath.Join(dir, name))
	return listSave(dir, out)
}

// blockPageConfig represents the block page configuration.
type blockPageConfig struct {
	Caption string `json:"caption"`
	Image   string `json:"image"`
	Enabled bool   `json:"enabled"`
}

// blockPageConfigHandler handles block page configuration requests.
func blockPageConfigHandler(w http.ResponseWriter, r *http.Request) {
	cfg := loadConfig()
	switch r.Method {
	case http.MethodGet:
		writeJSON(w, readBlockConfig(cfg.blockCfgPath))
	case http.MethodPost:
		var bc blockPageConfig
		if err := json.NewDecoder(r.Body).Decode(&bc); err != nil {
			http.Error(w, "invalid json", http.StatusBadRequest)
			return
		}
		if err := writeBlockConfig(cfg.blockCfgPath, bc); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		writeJSON(w, map[string]any{"ok": true})
	default:
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
	}
}

// readBlockConfig reads the block page configuration.
func readBlockConfig(path string) blockPageConfig {
	data := readFile(path)
	if data == "" {
		return blockPageConfig{Caption: "I saw that.", Image: "Jesus.jpg", Enabled: true}
	}
	var cfg blockPageConfig
	_ = json.Unmarshal([]byte(data), &cfg)
	if cfg.Caption == "" {
		cfg.Caption = "I saw that."
	}
	if cfg.Image == "" {
		cfg.Image = "Jesus.jpg"
	}
	return cfg
}

// writeBlockConfig saves the block page configuration.
func writeBlockConfig(path string, cfg blockPageConfig) error {
	b, _ := json.MarshalIndent(cfg, "", "  ")
	return writeFileAtomic(path, b)
}

// blockPageHandler creates a handler that serves the block page.
func blockPageHandler(cfg config) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		bc := readBlockConfig(cfg.blockCfgPath)
		if !bc.Enabled {
			http.NotFound(w, r)
			return
		}
		imgURL := "/assets/" + bc.Image
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		_, _ = fmt.Fprintf(w, `<!doctype html><html><head><title>Blocked</title></head><body style="font-family:Arial;text-align:center;margin:2rem;"><img alt="Blocked" src="%s" style="max-width:60%%;height:auto;"/><h2>%s</h2></body></html>`, imgURL, bc.Caption)
	}
}

// updateResult represents the result of an update check.
type updateResult struct {
	UpdatesAvailable bool                `json:"updatesAvailable"`
	Items           []map[string]string `json:"items"`
	CheckedAt       string              `json:"checkedAt"`
	Error           string              `json:"error,omitempty"`
}

// updateCheck checks for available updates.
func updateCheck(cfg config) updateResult {
	res := updateResult{CheckedAt: time.Now().UTC().Format(time.RFC3339)}
	if cfg.upstreamFile == "" {
		res.Error = "missing upstream file"
		return res
	}

	data := readFile(cfg.upstreamFile)
	if data == "" {
		res.Error = "upstream versions not found"
		return res
	}

	type repoInfo struct {
		URL      string `json:"url"`
		Commit   string `json:"commit"`
		Describe string `json:"describe"`
	}
	var parsed struct {
		Repos map[string]repoInfo `json:"repos"`
	}
	if err := json.Unmarshal([]byte(data), &parsed); err != nil {
		res.Error = "invalid versions.json"
		return res
	}

	for name, info := range parsed.Repos {
		remote := strings.TrimSpace(string(execCommandOutput("git", "ls-remote", info.URL, "HEAD")))
		remoteSHA := strings.Fields(remote)
		latest := ""
		if len(remoteSHA) > 0 {
			latest = remoteSHA[0]
		}
		item := map[string]string{
			"name":   name,
			"url":    info.URL,
			"local":  info.Commit,
			"remote": latest,
		}
		if latest != "" && info.Commit != "" && latest != info.Commit {
			item["status"] = "update-available"
			res.UpdatesAvailable = true
		} else {
			item["status"] = "up-to-date"
		}
		res.Items = append(res.Items, item)
	}

	if cfg.repoURL != "" {
		remote := strings.TrimSpace(string(execCommandOutput("git", "ls-remote", cfg.repoURL, "HEAD")))
		remoteSHA := strings.Fields(remote)
		latest := ""
		if len(remoteSHA) > 0 {
			latest = remoteSHA[0]
		}
		local := strings.TrimSpace(string(execCommandOutput("git", "rev-parse", "HEAD")))
		item := map[string]string{"name": "narrowgate", "url": cfg.repoURL, "local": local, "remote": latest}
		if latest != "" && local != "" && latest != local {
			item["status"] = "update-available"
			res.UpdatesAvailable = true
		} else {
			item["status"] = "up-to-date"
		}
		res.Items = append(res.Items, item)
	}
	return res
}

// updateApplyHandler handles update application requests.
func updateApplyHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}

	if !commandExists("systemctl") {
		http.Error(w, "systemctl not available", http.StatusNotImplemented)
		return
	}

	args := []string{"systemctl", "start", "narrowgate-update.service"}
	if commandExists("sudo") {
		args = append([]string{"sudo"}, args...)
	}

	if err := execCommand(args[0], args[1:]...); err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	writeJSON(w, map[string]any{"ok": true})
}

// phpUIProxy creates a reverse proxy to the PHP web UI.
func phpUIProxy(addr string) http.Handler {
	target := &url.URL{Scheme: "http", Host: addr}
	proxy := httputil.NewSingleHostReverseProxy(target)
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		r.URL.Scheme = target.Scheme
		r.URL.Host = target.Host
		r.Host = target.Host
		r.URL.Path = strings.TrimPrefix(r.URL.Path, "/admin")
		if r.URL.Path == "" {
			r.URL.Path = "/"
		}
		proxy.ServeHTTP(w, r)
	})
}

// withAPIToken wraps a handler with API token authentication.
func withAPIToken(token string, next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if token == "" {
			http.Error(w, "api token not configured", http.StatusForbidden)
			return
		}

		h := r.Header.Get("X-NarrowGate-Token")
		if h == "" {
			auth := r.Header.Get("Authorization")
			if strings.HasPrefix(auth, "Bearer ") {
				h = strings.TrimPrefix(auth, "Bearer ")
			}
		}

		if subtleCompare(h, token) {
			next(w, r)
			return
		}
		http.Error(w, "unauthorized", http.StatusUnauthorized)
	}
}

// subtleCompare performs constant-time string comparison.
func subtleCompare(a, b string) bool {
	if len(a) != len(b) {
		return false
	}
	var res byte
	for i := 0; i < len(a); i++ {
		res |= a[i] ^ b[i]
	}
	return res == 0
}

// writeJSON writes JSON response.
func writeJSON(w http.ResponseWriter, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	enc := json.NewEncoder(w)
	_ = enc.Encode(v)
}

// execCommand executes a system command.
func execCommand(name string, args ...string) error {
	cmd := exec.Command(name, args...)
	return cmd.Run()
}

// execCommandOutput executes a command and returns output.
func execCommandOutput(name string, args ...string) []byte {
	cmd := exec.Command(name, args...)
	out, _ := cmd.Output()
	return out
}

// commandExists checks if a command is available.
func commandExists(name string) bool {
	_, err := exec.LookPath(name)
	return err == nil
}

// readFile reads a file and returns its contents.
func readFile(path string) string {
	if path == "" {
		return ""
	}
	b, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	return string(b)
}

// writeFileAtomic writes a file atomically.
func writeFileAtomic(path string, data []byte) error {
	dir := filepath.Dir(path)
	if err := os.MkdirAll(dir, 0755); err != nil {
		return fmt.Errorf("failed to create directory: %w", err)
	}
	tmp := path + ".tmp"
	if err := os.WriteFile(tmp, data, 0644); err != nil {
		return fmt.Errorf("failed to write temp file: %w", err)
	}
	return os.Rename(tmp, path)
}

// newDBLogger creates a new database logger instance.
// Note: This is also defined earlier for documentation purposes.
// This duplicate definition is intentional to maintain compatibility.

// rcode extracts the DNS response code from a response packet.
func rcode(resp []byte) int {
	if len(resp) < 4 {
		return -1
	}
	return int(resp[3] & 0x0F)
}

// loadConfig loads configuration from environment variables.
func loadConfig() config {
	httpAddr := getenv("NARROWGATE_HTTP_ADDR", "")
	if httpAddr == "" {
		httpAddr = getenv("NARROWGATE_ADDR", ":8080")
	}

	return config{
		httpAddr:     httpAddr,
		httpsAddr:    getenv("NARROWGATE_HTTPS_ADDR", ""),
		tlsCert:      getenv("NARROWGATE_TLS_CERT", "/etc/narrowgate/tls/server.crt"),
		tlsKey:       getenv("NARROWGATE_TLS_KEY", "/etc/narrowgate/tls/server.key"),
		phpUIAddr:    getenv("NARROWGATE_PHP_UI_ADDR", "127.0.0.1:9080"),
		apiTokenFile: getenv("NARROWGATE_API_TOKEN_FILE", "/etc/narrowgate/api.token"),
		listsDir:     getenv("NARROWGATE_LISTS_DIR", "/opt/narrowgate/lists"),
		blockCfgPath: getenv("NARROWGATE_BLOCKPAGE_CONFIG", "/etc/narrowgate/blockpage.json"),
		assetsDir:    getenv("NARROWGATE_ASSETS_DIR", "/opt/narrowgate/assets"),
		repoURL:      getenv("NARROWGATE_REPO_URL", ""),
		dnsAddr:      getenvDefaultIfUnset("NARROWGATE_DNS_ADDR", ":53"),
		upstreamDNS:  getenv("NARROWGATE_UPSTREAM_DNS", "127.0.0.1:5335"),
		upstreamFile: getenv("NARROWGATE_UPSTREAM_FILE", "/usr/share/narrowgate/upstream/versions.json"),
		dbPath:       getenv("NARROWGATE_DB_PATH", "/etc/pihole/pihole-FTL.db"),
		dbEnabled:    getenvBool("NARROWGATE_DB_ENABLED", true),
		dbBusy:       time.Duration(getenvInt("NARROWGATE_DB_BUSY_TIMEOUT_MS", 5000)) * time.Millisecond,
		dnsTimeout:   time.Duration(getenvInt("NARROWGATE_DNS_TIMEOUT_MS", 2000)) * time.Millisecond,
	}
}

// getenvDefaultIfUnset returns env value or default if key is unset.
func getenvDefaultIfUnset(key, def string) string {
	if v, ok := os.LookupEnv(key); ok && v != "" {
		return v
	}
	return def
}

// getenv returns env value or default.
func getenv(key, def string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return def
}

// getenvBool returns env value as bool or default.
func getenvBool(key string, def bool) bool {
	if v := os.Getenv(key); v != "" {
		switch strings.ToLower(v) {
		case "1", "true", "yes", "on":
			return true
		case "0", "false", "no", "off":
			return false
		}
	}
	return def
}

// getenvInt returns env value as int or default.
func getenvInt(key string, def int) int {
	if v := os.Getenv(key); v != "" {
		if n, err := strconv.Atoi(v); err == nil {
			return n
		}
	}
	return def
}

// fileExists checks if a file exists.
func fileExists(path string) bool {
	if path == "" {
		return false
	}
	_, err := os.Stat(path)
	return err == nil
}
