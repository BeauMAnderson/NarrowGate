# Windows Installation Script for Narrow Gate
# Run as Administrator or with elevated privileges

param(
    [string]$InstallDir = "$env:LOCALAPPDATA\NarrowGate",
    [string]$DataDir = "$env:APPDATA\NarrowGate",
    [switch]$Service,
    [switch]$Uninstall
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

# Colors for output
function Write-Step { param($Message) Write-Host "[*] $Message" -ForegroundColor Cyan }
function Write-Success { param($Message) Write-Host "[+] $Message" -ForegroundColor Green }
function Write-Warning { param($Message) Write-Host "[!] $Message" -ForegroundColor Yellow }
function Write-Error { param($Message) Write-Host "[-] $Message" -ForegroundColor Red }

$Script:ExitCode = 0

function Get-AdminStatus {
    $currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    return $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Install-Prerequisites {
    Write-Step "Checking prerequisites..."

    # Check for Go
    $goVersion = & go version 2>$null
    if (-not $goVersion) {
        Write-Error "Go is not installed. Please install Go 1.21 or later."
        Write-Host "Download from: https://go.dev/dl/" -ForegroundColor Yellow
        $Script:ExitCode = 1
        return
    }
    Write-Success "Go found: $goVersion"

    # Check for Git
    $gitVersion = & git --version 2>$null
    if (-not $gitVersion) {
        Write-Warning "Git is not installed. Download from: https://git-scm.com/download/win"
    } else {
        Write-Success "Git found: $gitVersion"
    }
}

function New-Directories {
    Write-Step "Creating directories..."
    New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
    New-Item -ItemType Directory -Force -Path "$DataDir\logs" | Out-Null
    New-Item -ItemType Directory -Force -Path "$DataDir\assets" | Out-Null
    New-Item -ItemType Directory -Force -Path "$DataDir\lists" | Out-Null
    New-Item -ItemType Directory -Force -Path "$DataDir\config" | Out-Null
    Write-Success "Directories created at $InstallDir and $DataDir"
}

function Copy-Files {
    Write-Step "Copying application files..."
    $root = Split-Path -Parent $MyInvocation.MyCommand.Path | Split-Path -Parent

    # Copy assets
    Copy-Item -Path "$root\assets\*" -Destination "$DataDir\assets\" -Recurse -Force

    # Copy UI
    Copy-Item -Path "$root\ui-php\*" -Destination "$InstallDir\ui\" -Recurse -Force

    Write-Success "Files copied"
}

function Initialize-Config {
    Write-Step "Initializing configuration..."

    $configPath = "$DataDir\config\narrowgate.env"
    $tokenPath = "$DataDir\config\api.token"

    if (-not (Test-Path $configPath)) {
        @"
NARROWGATE_ADDR=:8080
NARROWGATE_HTTP_ADDR=:8080
NARROWGATE_HTTPS_ADDR=
NARROWGATE_PHP_UI_ADDR=127.0.0.1:9080
NARROWGATE_DNS_ADDR=:53
NARROWGATE_UPSTREAM_DNS=8.8.8.8:53
NARROWGATE_LISTS_DIR=$DataDir\lists
NARROWGATE_ASSETS_DIR=$DataDir\assets
NARROWGATE_BLOCKPAGE_CONFIG=$DataDir\config\blockpage.json
NARROWGATE_DB_ENABLED=true
NARROWGATE_DB_PATH=$DataDir\pihole.db
NARROWGATE_UI_USER=admin
NARROWGATE_UI_PASS=
"@ | Set-Content -Path $configPath -Encoding UTF8
    }

    if (-not (Test-Path $tokenPath)) {
        $token = -join ((1..32) | ForEach-Object { '{0:x}' -f (Get-Random -Maximum 16) })
        $token | Set-Content -Path $tokenPath -Encoding UTF8
        Write-Success "API token generated"
    }

    Write-Success "Configuration initialized"
}

function Build-Binary {
    Write-Step "Building Narrow Gate binary..."
    $root = Split-Path -Parent $MyInvocation.MyCommand.Path | Split-Path -Parent

    $VERSION = Get-Content "$root\VERSION" -Raw | ForEach-Object { $_.Trim() }
    $COMMIT = git -C $root rev-parse --short HEAD 2>$null
    if (-not $COMMIT) { $COMMIT = "dev" }
    $BUILD_TIME = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")

    Push-Location $root
    try {
        & go build -ldflags "-X main.version=$VERSION -X main.commit=$COMMIT -X main.buildTime=$BUILD_TIME" `
            -o "$InstallDir\narrowgate.exe" ./cmd/narrowgate
        if ($LASTEXITCODE -ne 0) { throw "Build failed" }
    }
    finally {
        Pop-Location
    }

    Write-Success "Binary built: $InstallDir\narrowgate.exe"
}

function Register-Service {
    if (-not (Get-AdminStatus)) {
        Write-Warning "Administrator privileges required to register as a service."
        Write-Host "Run the script as Administrator to enable service installation." -ForegroundColor Yellow
        return
    }

    Write-Step "Registering Windows service..."
    $exePath = "$InstallDir\narrowgate.exe"
    $envFile = "$DataDir\config\narrowgate.env"

    $existingService = Get-Service -Name "NarrowGate" -ErrorAction SilentlyContinue
    if ($existingService) {
        Stop-Service -Name "NarrowGate" -Force -ErrorAction SilentlyContinue
        sc.exe delete "NarrowGate" | Out-Null
    }

    $envContent = Get-Content $envFile -Raw
    $quotedEnvFile = '"' + $envFile.Replace('\', '\\') + '"'

    sc.exe create "NarrowGate" binPath= "$exePath --env $quotedEnvFile" start= auto DisplayName= "Narrow Gate DNS Service"
    sc.exe failure "NarrowGate" reset= 86400 actions= restart/60000/restart/60000/restart/60000

    # Set service recovery options
    Write-Success "Service registered. Start with: Start-Service NarrowGate"
}

function Start-Application {
    Write-Step "Starting Narrow Gate..."
    $exePath = "$InstallDir\narrowgate.exe"
    $envFile = "$DataDir\config\narrowgate.env"

    # Set environment variables
    $envContent = Get-Content $envFile -Raw
    foreach ($line in ($envContent -split "`n")) {
        $line = $line.Trim()
        if ($line -and -not $line.StartsWith('#')) {
            $parts = $line -split '=', 2
            if ($parts.Count -eq 2) {
                $key = $parts[0].Trim()
                $value = $parts[1].Trim()
                [System.Environment]::SetEnvironmentVariable($key, $value, 'Process')
            }
        }
    }

    $process = Start-Process -FilePath $exePath -PassThru -WindowStyle Hidden
    if ($process) {
        Write-Success "Narrow Gate started (PID: $($process.Id))"
        Write-Host "Access the web UI at: http://localhost:8080" -ForegroundColor Cyan
    } else {
        Write-Error "Failed to start Narrow Gate"
        $Script:ExitCode = 1
    }
}

function Do-Uninstall {
    Write-Step "Uninstalling Narrow Gate..."

    if (Get-AdminStatus) {
        $service = Get-Service -Name "NarrowGate" -ErrorAction SilentlyContinue
        if ($service) {
            Stop-Service -Name "NarrowGate" -Force -ErrorAction SilentlyContinue
            sc.exe delete "NarrowGate" | Out-Null
            Write-Success "Service removed"
        }
    }

    Write-Warning "To complete uninstallation, manually delete:"
    Write-Host "  - $InstallDir" -ForegroundColor Yellow
    Write-Host "  - $DataDir" -ForegroundColor Yellow

    Write-Success "Uninstallation complete"
}

# Main execution
Write-Host ""
Write-Host "========================================" -ForegroundColor Magenta
Write-Host "  Narrow Gate - Windows Installer" -ForegroundColor Magenta
Write-Host "========================================" -ForegroundColor Magenta
Write-Host ""

if ($Uninstall) {
    Do-Uninstall
    exit $Script:ExitCode
}

Write-Host "Install directory: $InstallDir" -ForegroundColor DarkGray
Write-Host "Data directory: $DataDir" -ForegroundColor DarkGray
Write-Host ""

Install-Prerequisites
if ($Script:ExitCode -ne 0) { exit $Script:ExitCode }

New-Directories
Copy-Files
Initialize-Config
Build-Binary

if ($Service) {
    Register-Service
} else {
    Start-Application
}

Write-Host ""
Write-Success "Installation complete!"
Write-Host ""
Write-Host "Usage:" -ForegroundColor Cyan
Write-Host "  To run: $InstallDir\narrowgate.exe" -ForegroundColor White
Write-Host "  To install as service (Admin): .\scripts\install.ps1 -Service" -ForegroundColor White
Write-Host "  To uninstall: .\scripts\install.ps1 -Uninstall" -ForegroundColor White
Write-Host ""

exit $Script:ExitCode
