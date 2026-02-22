#Requires -Version 5.1
<#
.SYNOPSIS
    OpenClaw Secure Installer — Windows Edition
    By: OpenClaw Secure Install Service

.DESCRIPTION
    Automated, secure installation of OpenClaw AI agent on Windows.
    - Checks/installs Node.js 22+
    - Installs OpenClaw globally via npm
    - Creates hardened configuration (loopback, token auth, no elevated)
    - Locks file permissions
    - Runs onboarding + security audit

.NOTES
    Run as: .\install-openclaw.ps1
    Do NOT run as Administrator (the script enforces non-admin).
#>

param(
    [switch]$SkipNodeCheck,
    [switch]$SkipOnboarding,
    [string]$CustomerName = ""
)

# ─── Colors & Output ─────────────────────────────────────────────────
function Write-Step  { param($msg) Write-Host "`n[$script:stepNum/$script:totalSteps] $msg" -ForegroundColor Cyan; $script:stepNum++ }
function Write-Ok    { param($msg) Write-Host "  [OK] $msg" -ForegroundColor Green }
function Write-Warn  { param($msg) Write-Host "  [!] $msg" -ForegroundColor Yellow }
function Write-Fail  { param($msg) Write-Host "  [FAIL] $msg" -ForegroundColor Red }

$script:stepNum = 1
$script:totalSteps = 8

# ─── Banner ───────────────────────────────────────────────────────────
Write-Host ""
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "   OpenClaw Secure Installer — Windows" -ForegroundColor White
Write-Host "   Secure Install Service" -ForegroundColor DarkGray
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

if ($CustomerName) {
    Write-Host "  Customer: $CustomerName" -ForegroundColor White
}
Write-Host "  Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm')" -ForegroundColor DarkGray
Write-Host ""

# ─── Step 1: Check not running as admin ──────────────────────────────
Write-Step "Checking execution context"

$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    Write-Fail "Do NOT run this script as Administrator!"
    Write-Fail "OpenClaw should run under your regular user account for security."
    Write-Host ""
    Write-Host "  Right-click PowerShell and open normally (not 'Run as Administrator')." -ForegroundColor Yellow
    exit 1
}
Write-Ok "Running as regular user: $env:USERNAME"

# ─── Step 2: Check Node.js ───────────────────────────────────────────
Write-Step "Checking Node.js"

if (-not $SkipNodeCheck) {
    $nodeCmd = Get-Command node -ErrorAction SilentlyContinue
    if (-not $nodeCmd) {
        Write-Fail "Node.js is not installed."
        Write-Host ""
        Write-Host "  Please install Node.js 22 LTS from: https://nodejs.org/en/download" -ForegroundColor Yellow
        Write-Host "  After installing, restart PowerShell and run this script again." -ForegroundColor Yellow
        exit 1
    }

    $nodeVersion = (node --version 2>$null) -replace '^v', ''
    $nodeMajor = [int]($nodeVersion -split '\.')[0]

    if ($nodeMajor -lt 22) {
        Write-Fail "Node.js version $nodeVersion is too old (need 22+)."
        Write-Host ""
        Write-Host "  Please upgrade Node.js from: https://nodejs.org/en/download" -ForegroundColor Yellow
        exit 1
    }
    Write-Ok "Node.js v$nodeVersion"

    # Check npm
    $npmVersion = (npm --version 2>$null)
    if (-not $npmVersion) {
        Write-Fail "npm not found. Reinstall Node.js."
        exit 1
    }
    Write-Ok "npm v$npmVersion"
} else {
    Write-Warn "Node.js check skipped (--SkipNodeCheck)"
}

# ─── Step 3: Install OpenClaw ────────────────────────────────────────
Write-Step "Installing OpenClaw"

Write-Host "  Installing openclaw@latest globally..." -ForegroundColor DarkGray
$installResult = npm install -g openclaw@latest 2>&1

if ($LASTEXITCODE -ne 0) {
    # Check if it's the node-gyp / Visual Studio error
    $isGyp = $installResult | Select-String -Pattern "gyp ERR|node-gyp|Visual Studio"
    if ($isGyp) {
        Write-Warn "node-gyp error detected — retrying with --ignore-scripts"
        $installResult = npm install -g --ignore-scripts openclaw@latest 2>&1
        if ($LASTEXITCODE -ne 0) {
            Write-Fail "Installation failed even with --ignore-scripts."
            Write-Host $installResult -ForegroundColor Red
            exit 1
        }
        Write-Ok "OpenClaw installed (--ignore-scripts, Discord voice disabled)"
    } else {
        Write-Fail "npm install failed:"
        Write-Host $installResult -ForegroundColor Red
        exit 1
    }
} else {
    Write-Ok "OpenClaw installed successfully"
}

# Verify
$ocVersion = openclaw --version 2>$null
if (-not $ocVersion) {
    Write-Fail "openclaw command not found after install. Check your PATH."
    exit 1
}
Write-Ok "OpenClaw version: $ocVersion"

# ─── Step 4: Generate secure token ──────────────────────────────────
Write-Step "Generating secure authentication token"

$token = node -e "console.log(require('crypto').randomBytes(32).toString('hex'))" 2>$null
if (-not $token -or $token.Length -lt 32) {
    Write-Fail "Failed to generate token."
    exit 1
}
Write-Ok "Token generated (64 hex chars)"

# ─── Step 5: Create secure configuration ─────────────────────────────
Write-Step "Creating secure configuration"

$openclawDir = Join-Path $env:USERPROFILE ".openclaw"
$configPath  = Join-Path $openclawDir "openclaw.json"

# Create directory if missing
if (-not (Test-Path $openclawDir)) {
    New-Item -ItemType Directory -Path $openclawDir -Force | Out-Null
    Write-Ok "Created $openclawDir"
}

# Build config (no json5 comments — pure JSON)
$config = @{
    gateway = @{
        mode = "local"
        bind = "loopback"
        auth = @{
            mode  = "token"
            token = $token
        }
        trustedProxies = @("127.0.0.1")
    }
    tools = @{
        fs = @{
            workspaceOnly = $false
        }
        exec = @{
            timeoutSec   = 1800
            notifyOnExit = $true
        }
        web = @{
            search = @{ enabled = $true }
            fetch  = @{ enabled = $true }
        }
        elevated = @{
            enabled   = $false
            allowFrom = @{}
        }
        deny = @("gateway")
    }
    agents = @{
        defaults = @{
            sandbox = @{
                workspaceAccess = "rw"
            }
        }
    }
    logging = @{
        redactSensitive = "tools"
    }
    discovery = @{
        mdns = @{
            mode = "minimal"
        }
    }
} | ConvertTo-Json -Depth 6

# Write config
Set-Content -Path $configPath -Value $config -Encoding UTF8
Write-Ok "Configuration written to $configPath"

# ─── Step 6: Lock file permissions ────────────────────────────────────
Write-Step "Locking file permissions"

# Remove inheritance and grant only current user full control
$icaclsResult = icacls $openclawDir /inheritance:r /grant:r "${env:USERNAME}:(OI)(CI)F" 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Ok "Permissions locked: only $env:USERNAME can access $openclawDir"
} else {
    Write-Warn "icacls returned non-zero. Check permissions manually."
    Write-Host "  $icaclsResult" -ForegroundColor Yellow
}

# ─── Step 7: Onboarding ──────────────────────────────────────────────
Write-Step "Running onboarding"

if (-not $SkipOnboarding) {
    Write-Host "  Starting OpenClaw onboarding wizard..." -ForegroundColor DarkGray
    Write-Host "  The wizard will ask about: LLM model, API key, channels, daemon." -ForegroundColor DarkGray
    Write-Host ""
    openclaw onboard --install-daemon
    if ($LASTEXITCODE -ne 0) {
        Write-Warn "Onboarding exited with errors. You can re-run later: openclaw onboard --install-daemon"
    } else {
        Write-Ok "Onboarding complete"
    }
} else {
    Write-Warn "Onboarding skipped (--SkipOnboarding). Run manually: openclaw onboard --install-daemon"
}

# ─── Step 8: Security audit ──────────────────────────────────────────
Write-Step "Running security audit"

Write-Host "  Running openclaw doctor..." -ForegroundColor DarkGray
openclaw doctor 2>$null

Write-Host ""
Write-Host "  Running deep security audit..." -ForegroundColor DarkGray
$auditResult = openclaw security audit --deep 2>&1
Write-Host $auditResult

$criticalCount = ($auditResult | Select-String -Pattern "\d+ critical" -AllMatches).Matches.Value
if ($criticalCount -match "0 critical") {
    Write-Ok "Security audit passed: 0 critical issues"
} else {
    Write-Warn "Security audit found issues. Review output above."
}

# ─── Summary ──────────────────────────────────────────────────────────
Write-Host ""
Write-Host "=============================================" -ForegroundColor Green
Write-Host "   Installation Complete!" -ForegroundColor White
Write-Host "=============================================" -ForegroundColor Green
Write-Host ""
Write-Host "  OpenClaw version : $ocVersion" -ForegroundColor White
Write-Host "  Config location  : $configPath" -ForegroundColor White
Write-Host "  Token            : saved in config (do NOT share)" -ForegroundColor White
Write-Host ""
Write-Host "  Security summary:" -ForegroundColor Cyan
Write-Host "    Gateway        : loopback only (localhost)" -ForegroundColor White
Write-Host "    Auth           : token required" -ForegroundColor White
Write-Host "    Elevated       : disabled" -ForegroundColor White
Write-Host "    Self-modify    : blocked (deny: gateway)" -ForegroundColor White
Write-Host "    Logs           : sensitive data redacted" -ForegroundColor White
Write-Host "    Network        : minimal mDNS discovery" -ForegroundColor White
Write-Host "    Permissions    : $env:USERNAME only" -ForegroundColor White
Write-Host ""

if ($CustomerName) {
    # Save installation receipt
    $receiptPath = Join-Path $openclawDir "install-receipt.txt"
    $receipt = @"
OpenClaw Secure Installation Receipt
=====================================
Customer    : $CustomerName
Date        : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
Version     : $ocVersion
Node.js     : $(node --version)
npm         : $(npm --version)
Config      : $configPath
Installer   : OpenClaw Secure Install Service
"@
    Set-Content -Path $receiptPath -Value $receipt -Encoding UTF8
    Write-Ok "Installation receipt saved: $receiptPath"
}

Write-Host "  Done! The agent is ready to use." -ForegroundColor Green
Write-Host ""
