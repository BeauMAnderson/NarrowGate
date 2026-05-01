#!/usr/bin/env pwsh
# =============================================================================
# Narrow Gate - Git Push Script
# Initialize and push to a new GitHub repository
# =============================================================================
# 
# Usage:
#   .\scripts\git-push.ps1 -RepoUrl "https://github.com/your-org/narrowgate"
#   .\scripts\git-push.ps1 -RepoUrl "https://github.com/your-org/narrowgate" -Branch "main"
#
# =============================================================================

param(
    [Parameter(Mandatory=$true, HelpMessage="GitHub repository URL (e.g., https://github.com/your-org/narrowgate)")]
    [string]$RepoUrl,
    
    [Parameter(HelpMessage="Branch name to push to")]
    [string]$Branch = "main",
    
    [Parameter(HelpMessage="Commit message")]
    [string]$CommitMessage = "",
    
    [Parameter(HelpMessage="Force push (use with caution)")]
    [switch]$Force,
    
    [Parameter(HelpMessage="Open repository URL in browser after push")]
    [switch]$OpenBrowser,
    
    [Parameter(HelpMessage="Create repository if it doesn't exist on GitHub")]
    [switch]$CreateRepo,
    
    [Parameter(HelpMessage="GitHub personal access token (or set GITHUB_TOKEN env variable)")]
    [string]$Token = ""
)

# Colors
$Colors = @{
    Success = [ConsoleColor]::Green
    Error   = [ConsoleColor]::Red
    Warning = [ConsoleColor]::Yellow
    Info    = [ConsoleColor]::Cyan
    Header  = [ConsoleColor]::Magenta
}

function Write-Section {
    param([string]$Text)
    Write-Host ""
    Write-Host ("=" * 60) -ForegroundColor $Colors.Header
    Write-Host "  $Text" -ForegroundColor $Colors.Header
    Write-Host ("=" * 60) -ForegroundColor $Colors.Header
    Write-Host ""
}

function Write-Step {
    param([string]$Text)
    Write-Host "[*] $Text" -ForegroundColor $Colors.Info
}

function Write-OK {
    param([string]$Text)
    Write-Host "[+] $Text" -ForegroundColor $Colors.Success
}

function Write-Warn {
    param([string]$Text)
    Write-Host "[!] $Text" -ForegroundColor $Colors.Warning
}

function Write-Err {
    param([string]$Text)
    Write-Host "[-] $Text" -ForegroundColor $Colors.Error
}

# Get GitHub token from environment if not provided
if ([string]::IsNullOrEmpty($Token)) {
    $Token = $env:GITHUB_TOKEN
}

# Get project root
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProjectRoot = Split-Path -Parent $ScriptDir

Set-Location $ProjectRoot

Write-Section "Narrow Gate - Git Push Script"

# Validate Git installation
Write-Step "Checking Git installation..."
$gitVersion = git --version 2>$null
if (-not $gitVersion) {
    Write-Err "Git is not installed. Please install Git first."
    Write-Host "Download from: https://git-scm.com/download" -ForegroundColor Yellow
    exit 1
}
Write-OK "Git found: $gitVersion"

# Check if already a git repository
$isGitRepo = Test-Path ".git"
if ($isGitRepo) {
    Write-Step "Git repository already exists"
    
    # Check for uncommitted changes
    $status = git status --porcelain 2>$null
    if ($status) {
        Write-Warn "Uncommitted changes detected:"
        git status --short
        $response = Read-Host "Commit changes? [Y/n]"
        if ($response -ne "n" -and $response -ne "N") {
            if ([string]::IsNullOrEmpty($CommitMessage)) {
                $CommitMessage = "chore: commit all changes before push"
            }
            git add -A
            git commit -m $CommitMessage
            Write-OK "Changes committed"
        }
    }
} else {
    Write-Step "Initializing Git repository..."
    git init
    Write-OK "Git repository initialized"
}

# Configure Git user if not set
Write-Step "Configuring Git user..."
$currentUser = git config user.name 2>$null
if ([string]::IsNullOrEmpty($currentUser)) {
    $gitUser = Read-Host "Enter your GitHub username"
    $gitEmail = Read-Host "Enter your GitHub email"
    git config user.name $gitUser
    git config user.email "$gitEmail@users.noreply.github.com"
    Write-OK "Git user configured"
} else {
    Write-OK "Git user already configured: $currentUser"
}

# Validate repository URL
Write-Step "Validating repository URL..."
if ($RepoUrl -notmatch "^https?://github\.com/[^/]+/[^/]+/?$") {
    Write-Err "Invalid GitHub URL format. Expected: https://github.com/org/repo"
    exit 1
}
Write-OK "Repository URL validated"

# Check if remote exists
$currentRemote = git remote get-url origin 2>$null
if ($currentRemote) {
    Write-Step "Current remote: $currentRemote"
    if ($currentRemote -ne $RepoUrl) {
        $response = Read-Host "Update remote URL to $RepoUrl? [Y/n]"
        if ($response -ne "n" -and $response -ne "N") {
            git remote set-url origin $RepoUrl
            Write-OK "Remote URL updated"
        }
    }
} else {
    Write-Step "Adding remote origin..."
    git remote add origin $RepoUrl
    Write-OK "Remote origin added"
}

# Create .github directory if it doesn't exist
if (-not (Test-Path ".github")) {
    New-Item -ItemType Directory -Force -Path ".github" | Out-Null
}

# Create workflows directory
if (-not (Test-Path ".github/workflows")) {
    New-Item -ItemType Directory -Force -Path ".github/workflows" | Out-Null
}

# Stage all files
Write-Step "Staging files..."
git add -A
Write-OK "Files staged"

# Check staged files
$stagedFiles = git diff --cached --name-only
if ($stagedFiles.Count -eq 0) {
    Write-Warn "No files to commit"
    $commitMessage = "chore: initial commit"
} elseif ([string]::IsNullOrEmpty($CommitMessage)) {
    Write-Host ""
    Write-Host "Staged files:" -ForegroundColor Cyan
    git diff --cached --name-only | ForEach-Object { Write-Host "  $_" }
    Write-Host ""
    $CommitMessage = Read-Host "Enter commit message (or press Enter for default)"
    if ([string]::IsNullOrEmpty($CommitMessage)) {
        $CommitMessage = "feat: narrow gate initial release

- Self-hosted DNS filtering with Pi-hole FTL and Unbound
- Cross-platform support (Linux, ARM64, Windows, macOS)
- REST API for configuration and management
- Automated upstream sync for Pi-hole and Unbound
- Docker and systemd support included"
    }
}

# Commit
Write-Step "Committing changes..."
git commit -m $CommitMessage
Write-OK "Changes committed"

# Push to remote
Write-Section "Pushing to GitHub"
Write-Step "Repository: $RepoUrl"
Write-Step "Branch: $Branch"

$pushArgs = @("push", "-u", "origin", $Branch)
if ($Force) {
    $pushArgs += "--force"
    Write-Warn "Force push enabled"
}

# Attempt push
$pushFailed = $false
try {
    git @pushArgs 2>&1 | ForEach-Object { Write-Host $_ }
    
    if ($LASTEXITCODE -ne 0) {
        $pushFailed = $true
    }
} catch {
    $pushFailed = $true
    Write-Err "Push failed: $_"
}

if ($pushFailed) {
    Write-Warn "Push failed. This may be because the repository doesn't exist yet."
    
    if ($CreateRepo -or $Token) {
        Write-Step "Attempting to create repository on GitHub..."
        
        # Extract owner and repo name from URL
        $urlParts = $RepoUrl -replace "https?://github\.com/", ""
        $owner = $urlParts.Split("/")[0]
        $repoName = $urlParts.Split("/")[1] -replace "\.git$", ""
        
        # Create repository via GitHub API
        $apiUrl = "https://api.github.com/user/repos"
        
        $body = @{
            name = $repoName
            description = "Self-hosted DNS filtering with Pi-hole FTL and Unbound DNS"
            homepage = "https://github.com/$owner/$repoName"
            private = $false
            has_issues = $true
            has_wiki = $true
            has_projects = $true
            auto_init = $false
        } | ConvertTo-Json
        
        try {
            $headers = @{
                Authorization = "token $Token"
                Accept = "application/vnd.github.v3+json"
                "Content-Type" = "application/json"
            }
            
            $response = Invoke-RestMethod -Uri $apiUrl -Method Post -Headers $headers -Body $body
            
            if ($response.id) {
                Write-OK "Repository created: $($response.html_url)"
                Write-Step "Retrying push..."
                git @pushArgs 2>&1 | ForEach-Object { Write-Host $_ }
            }
        } catch {
            Write-Err "Failed to create repository: $_"
            Write-Host ""
            Write-Host "Please create the repository manually at:" -ForegroundColor Yellow
            Write-Host "  https://github.com/new" -ForegroundColor Cyan
            Write-Host ""
            Write-Host "Then run:" -ForegroundColor Yellow
            Write-Host "  git push -u origin $Branch" -ForegroundColor Cyan
        }
    } else {
        Write-Host ""
        Write-Warn "If the repository doesn't exist, create it at:"
        Write-Host "  https://github.com/new" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Then run:" -ForegroundColor Yellow
        Write-Host "  git push -u origin $Branch" -ForegroundColor Cyan
    }
} else {
    Write-OK "Successfully pushed to $RepoUrl"
}

# Open in browser
if ($OpenBrowser) {
    Write-Step "Opening repository in browser..."
    Start-Process $RepoUrl
}

Write-Section "Done!"
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host "  1. Visit your repository: $RepoUrl" -ForegroundColor White
Write-Host "  2. Enable GitHub Actions (if not auto-enabled)" -ForegroundColor White
Write-Host "  3. Add secrets if needed (DOCKERHUB_TOKEN, etc.)" -ForegroundColor White
Write-Host "  4. Create your first release with a git tag" -ForegroundColor White
Write-Host ""
Write-Host "Useful commands:" -ForegroundColor Cyan
Write-Host "  git tag v0.1.0 && git push origin v0.1.0  # Create release" -ForegroundColor White
Write-Host ""

exit 0
