<?php
session_start();

$baseApi = 'http://127.0.0.1';
$tokenFile = '/etc/narrowgate/api.token';
$usersFile = '/etc/narrowgate/users.json';
$listsDir = '/opt/narrowgate/lists';
$blockCfg = '/etc/narrowgate/blockpage.json';

function api_request($method, $path, $body = null) {
    global $baseApi, $tokenFile;
    $token = trim(@file_get_contents($tokenFile));
    $headers = "Content-Type: application/json\r\n";
    if ($token !== '') {
        $headers .= "X-NarrowGate-Token: {$token}\r\n";
    }
    $opts = [
        'http' => [
            'method' => $method,
            'header' => $headers,
            'content' => $body ?? '',
            'timeout' => 5
        ]
    ];
    $ctx = stream_context_create($opts);
    $resp = @file_get_contents($baseApi . $path, false, $ctx);
    if ($resp === false) {
        return null;
    }
    return json_decode($resp, true);
}

function load_users() {
    global $usersFile;
    if (!file_exists($usersFile)) return [];
    $data = json_decode(file_get_contents($usersFile), true);
    return $data['users'] ?? [];
}

function authenticate($username, $password) {
    $users = load_users();
    foreach ($users as $u) {
        if ($u['username'] === $username && password_verify($password, $u['hash'])) {
            return true;
        }
    }
    return false;
}

function require_login() {
    if (empty($_SESSION['user'])) {
        header('Location: /login');
        exit;
    }
}

function render_header($title, $updates) {
    $banner = '';
    if (!empty($updates['updatesAvailable'])) {
        $banner = '<div class="banner">Updates available — visit <a href="/update">Update Wizard</a></div>';
    }
    echo '<!doctype html><html><head><meta charset="utf-8"><title>' . htmlspecialchars($title) . '</title>';
    echo '<link rel="stylesheet" href="/assets/style.css"></head><body>';
    echo $banner;
    echo '<nav><a href="/">Dashboard</a><a href="/config/dns">DNS</a><a href="/lists">Lists</a><a href="/blockpage">Block Page</a><a href="/update">Updates</a><a href="/logout">Logout</a></nav>';
}

function render_footer() {
    echo '</body></html>';
}

function load_lists() {
    global $listsDir;
    if (!file_exists($listsDir)) @mkdir($listsDir, 0755, true);
    $meta = $listsDir . '/lists.json';
    if (!file_exists($meta)) return [];
    $data = json_decode(file_get_contents($meta), true);
    return is_array($data) ? $data : [];
}

function save_lists($lists) {
    global $listsDir;
    $meta = $listsDir . '/lists.json';
    file_put_contents($meta, json_encode($lists, JSON_PRETTY_PRINT));
}

function load_block_cfg() {
    global $blockCfg;
    if (!file_exists($blockCfg)) {
        return ['caption' => 'I saw that.', 'image' => 'Jesus.jpg', 'enabled' => true];
    }
    $data = json_decode(file_get_contents($blockCfg), true);
    if (!is_array($data)) return ['caption' => 'I saw that.', 'image' => 'Jesus.jpg', 'enabled' => true];
    return $data;
}

function save_block_cfg($cfg) {
    global $blockCfg;
    file_put_contents($blockCfg, json_encode($cfg, JSON_PRETTY_PRINT));
}

$path = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);

if ($path === '/login') {
    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        $u = $_POST['username'] ?? '';
        $p = $_POST['password'] ?? '';
        if (authenticate($u, $p)) {
            $_SESSION['user'] = $u;
            header('Location: /');
            exit;
        }
        $error = 'Invalid credentials';
    }
    echo '<!doctype html><html><head><meta charset="utf-8"><title>Login</title><link rel="stylesheet" href="/assets/style.css"></head><body>';
    echo '<div class="login"><h1>Narrow Gate</h1>';
    if (!empty($error)) echo '<div class="error">' . htmlspecialchars($error) . '</div>';
    echo '<form method="post"><label>Username</label><input name="username"/><label>Password</label><input type="password" name="password"/><button type="submit">Login</button></form></div>';
    echo '</body></html>';
    exit;
}

if ($path === '/logout') {
    session_destroy();
    header('Location: /login');
    exit;
}

require_login();
$updates = api_request('GET', '/api/updates/check') ?? ['updatesAvailable' => false];

if ($path === '/config/dns' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    $target = $_POST['target'] ?? '';
    $content = $_POST['content'] ?? '';
    if ($target === 'unbound') {
        api_request('POST', '/api/config/unbound', $content);
    } elseif ($target === 'ftl') {
        api_request('POST', '/api/config/ftl', $content);
    }
}

if ($path === '/update' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    api_request('POST', '/api/updates/apply', json_encode(['apply' => true]));
}

if ($path === '/blockpage' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    $cfg = [
        'caption' => $_POST['caption'] ?? 'I saw that.',
        'image' => $_POST['image'] ?? 'Jesus.jpg',
        'enabled' => isset($_POST['enabled'])
    ];
    save_block_cfg($cfg);
}

if ($path === '/lists' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    $lists = load_lists();
    if (isset($_POST['toggle'])) {
        $name = $_POST['name'];
        foreach ($lists as &$l) {
            if ($l['name'] === $name) {
                $l['enabled'] = !$l['enabled'];
            }
        }
        save_lists($lists);
    } elseif (isset($_POST['delete'])) {
        $name = $_POST['name'];
        $lists = array_filter($lists, fn($l) => $l['name'] !== $name);
        @unlink($listsDir . '/' . $name);
        save_lists(array_values($lists));
    } elseif (isset($_POST['upload']) && isset($_FILES['file'])) {
        $name = basename($_FILES['file']['name']);
        if ($name) {
            @move_uploaded_file($_FILES['file']['tmp_name'], $listsDir . '/' . $name);
            $lists[] = ['name' => $name, 'enabled' => true, 'updatedAt' => time()];
            save_lists($lists);
        }
    }
}

// Render pages
if ($path === '/' || $path === '/dashboard') {
    $status = api_request('GET', '/api/status');
    $stats = api_request('GET', '/api/stats');
    render_header('Dashboard', $updates);
    echo '<h1>Dashboard</h1>';
    echo '<div class="cards">';
    if (!empty($status['services'])) {
        foreach ($status['services'] as $svc) {
            echo '<div class="card"><h3>' . htmlspecialchars($svc['name']) . '</h3><p>Active: ' . htmlspecialchars($svc['active']) . '</p><p>Enabled: ' . htmlspecialchars($svc['enabled']) . '</p><p>' . htmlspecialchars($svc['endpoint'] ?? '') . '</p></div>';
        }
    }
    echo '</div>';
    echo '<h2>Stats</h2>';
    echo '<p>Total: ' . htmlspecialchars($stats['total'] ?? '0') . '</p>';
    echo '<p>Last 24h: ' . htmlspecialchars($stats['last24h'] ?? '0') . '</p>';
    render_footer();
    exit;
}

if ($path === '/config/dns') {
    $cfg = api_request('GET', '/api/config') ?? [];
    render_header('DNS Config', $updates);
    echo '<h1>DNS Config</h1>';
    echo '<h2>Unbound</h2>';
    echo '<form method="post"><input type="hidden" name="target" value="unbound"/>';
    echo '<textarea name="content" rows="12">' . htmlspecialchars($cfg['unbound'] ?? '') . '</textarea><button type="submit">Save Unbound</button></form>';
    echo '<h2>FTL</h2>';
    echo '<form method="post"><input type="hidden" name="target" value="ftl"/>';
    echo '<textarea name="content" rows="12">' . htmlspecialchars($cfg['ftl'] ?? '') . '</textarea><button type="submit">Save FTL</button></form>';
    render_footer();
    exit;
}

if ($path === '/lists') {
    $lists = load_lists();
    render_header('Lists', $updates);
    echo '<h1>Lists</h1>';
    echo '<form method="post" enctype="multipart/form-data"><input type="file" name="file"/><button name="upload" type="submit">Upload</button></form>';
    echo '<table><tr><th>Name</th><th>Enabled</th><th>Actions</th></tr>';
    foreach ($lists as $l) {
        echo '<tr><td>' . htmlspecialchars($l['name']) . '</td><td>' . ($l['enabled'] ? 'yes' : 'no') . '</td><td>';
        echo '<form method="post" style="display:inline"><input type="hidden" name="name" value="' . htmlspecialchars($l['name']) . '"/><button name="toggle">Toggle</button></form>';
        echo '<form method="post" style="display:inline"><input type="hidden" name="name" value="' . htmlspecialchars($l['name']) . '"/><button name="delete">Delete</button></form>';
        echo '</td></tr>';
    }
    echo '</table>';
    render_footer();
    exit;
}

if ($path === '/blockpage') {
    $cfg = load_block_cfg();
    render_header('Block Page', $updates);
    echo '<h1>Block Page</h1>';
    echo '<form method="post">';
    echo '<label>Caption</label><input name="caption" value="' . htmlspecialchars($cfg['caption']) . '"/>';
    echo '<label>Image filename</label><input name="image" value="' . htmlspecialchars($cfg['image']) . '"/>';
    echo '<label><input type="checkbox" name="enabled" ' . (!empty($cfg['enabled']) ? 'checked' : '') . '/> Enabled</label>';
    echo '<button type="submit">Save</button></form>';
    render_footer();
    exit;
}

if ($path === '/update') {
    $u = api_request('GET', '/api/updates/check') ?? [];
    render_header('Updates', $updates);
    echo '<h1>Update Wizard</h1>';
    if (!empty($u['items'])) {
        echo '<table><tr><th>Component</th><th>Status</th><th>Local</th><th>Remote</th></tr>';
        foreach ($u['items'] as $it) {
            echo '<tr><td>' . htmlspecialchars($it['name'] ?? '') . '</td><td>' . htmlspecialchars($it['status'] ?? '') . '</td><td>' . htmlspecialchars($it['local'] ?? '') . '</td><td>' . htmlspecialchars($it['remote'] ?? '') . '</td></tr>';
        }
        echo '</table>';
    }
    echo '<form method="post"><button type="submit">Apply Update</button></form>';
    render_footer();
    exit;
}

// Default fallback
render_header('Dashboard', $updates);
echo '<h1>Unknown page</h1>';
render_footer();
