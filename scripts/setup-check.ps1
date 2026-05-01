# =============================================================================
# Narrow Gate - Initial Setup Checklist
# =============================================================================
# Run this script after cloning to prepare the repository for first use
# =============================================================================

@(
    # Colors
    @{ForegroundColor = 'Cyan';  BackgroundColor = 'Black'},
    @{ForegroundColor = 'Green'; BackgroundColor = 'Black'},
    @{ForegroundColor = 'Yellow'; BackgroundColor = 'Black'},
    @{ForegroundColor = 'Red';   BackgroundColor = 'Black'},
    @{ForegroundColor = 'Magenta'; BackgroundColor = 'Black'}
) | ForEach-Object { }

function Write-Check {
    param([string]$Text)
    Write-Host "[*] $Text" -ForegroundColor Cyan
}

function Write-Pass {
    param([string]$Text)
    Write-Host "[+] $Text" -ForegroundColor Green
}

function Write-Fail {
    param([string]$Text)
    Write-Host "[-] $Text" -ForegroundColor Red
}

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $ProjectRoot

Write-Host ""
Write-Host "========================================" -ForegroundColor Magenta
Write-Host "  Narrow Gate - Setup Verification" -ForegroundColor Magenta
Write-Host "========================================" -ForegroundColor Magenta
Write-Host ""

# Check 1: Git
Write-Check "Checking Git..."
try {
    $gitVersion = git --version 2>$null
    if ($gitVersion) {
        Write-Pass "Git installed: $gitVersion"
    } else {
        Write-Fail "Git not found"
    }
} catch {
    Write-Fail "Git not installed"
}

# Check 2: Go
Write-Check "Checking Go..."
try {
    $goVersion = go version 2>$null
    if ($goVersion) {
        Write-Pass "Go installed: $goVersion"
    } else {
        Write-Fail "Go not found"
    }
} catch {
    Write-Fail "Go not installed"
}

# Check 3: Required Files
Write-Check "Checking required files..."
$requiredFiles = @(
    "README.md",
    "go.mod",
    "VERSION",
    "LICENSE",
    "Dockerfile",
    "docker-compose.yml",
    "Makefile",
    ".gitignore",
    "cmd/narrowgate/main.go",
    "scripts/install.sh",
    "scripts/sync-upstream.sh",
    "scripts/build-upstream.sh",
    "packaging/systemd/narrowgate.service"
)

$missingFiles = @()
foreach ($file in $requiredFiles) {
    if (-not (Test-Path $file)) {
        $missingFiles += $file
    }
}

if ($missingFiles.Count -eq 0) {
    Write-Pass "All required files present ($($requiredFiles.Count) files)"
} else {
    Write-Fail "Missing files:"
    $missingFiles | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
}

# Check 4: GitHub Workflows
Write-Check "Checking GitHub workflows..."
$workflows = @(
    ".github/workflows/ci.yml",
    ".github/workflows/release.yml",
    ".github/workflows/upstream-sync.yml"
)

$missingWorkflows = @()
foreach ($wf in $workflows) {
    if (-not (Test-Path $wf)) {
        $missingWorkflows += $wf
    }
}

if ($missingWorkflows.Count -eq 0) {
    Write-Pass "All workflows present ($($workflows.Count) files)"
} else {
    Write-Fail "Missing workflows:"
    $missingWorkflows | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
}

# Check 5: Documentation
Write-Check "Checking documentation..."
$docs = @(
    "CONTRIBUTING.md"
)

$missingDocs = @()
foreach ($doc in $docs) {
    if (-not (Test-Path $doc)) {
        $missingDocs += $doc
    }
}

if ($missingDocs.Count -eq 0) {
    Write-Pass "Documentation complete"
} else {
    Write-Fail "Missing docs:"
    $missingDocs | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
}

# Summary
Write-Host ""
Write-Host "========================================" -ForegroundColor Magenta
Write-Host "  Setup Complete!" -ForegroundColor Magenta
Write-Host "========================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host "  1. Create a GitHub repository at https://github.com/new" -ForegroundColor White
Write-Host "  2. Push to your repo:" -ForegroundColor White
Write-Host '     .\scripts\git-push.ps1 -RepoUrl "https://github.com/your-org/narrowgate"' -ForegroundColor Yellow
Write-Host ""
Write-Host "  3. Or manually:" -ForegroundColor White
Write-Host "     git init" -ForegroundColor Yellow
Write-Host '     git remote add origin "https://github.com/your-org/narrowgate"' -ForegroundColor Yellow
Write-Host "     git add ." -ForegroundColor Yellow
Write-Host '     git commit -m "Initial release"' -ForegroundColor Yellow
Write-Host "     git push -u origin main" -ForegroundColor Yellow
Write-Host ""
Write-Host "After pushing:" -ForegroundColor Cyan
Write-Host "  - Enable GitHub Actions in your repository" -ForegroundColor White
Write-Host "  - Add secrets if needed (DOCKERHUB_TOKEN, etc.)" -ForegroundColor White
Write-Host "  - Create a release by tagging: git tag v0.1.0" -ForegroundColor White
Write-Host ""
