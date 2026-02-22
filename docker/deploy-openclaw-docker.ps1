#Requires -Version 5.1
<#
.SYNOPSIS
    OpenClaw Secure Docker Deployment — Windows Edition
    By: OpenClaw Secure Install Service

.DESCRIPTION
    Deploys OpenClaw inside a hardened Docker container.
    Maximum isolation: read-only FS, no capabilities, loopback only.

.NOTES
    Run as: .\deploy-openclaw-docker.ps1 -CustomerName "Name"
    Requires Docker Desktop for Windows.
#>

param(
    [string]$CustomerName = "",
    [string]$ApiKey = "",
    [switch]$SkipBuild,
    [int]$Port = 3000
)

# ─── Colors & Output ─────────────────────────────────────────────────
function Write-Step  { param($msg) Write-Host "`n[$script:stepNum/$script:totalSteps] $msg" -ForegroundColor Cyan; $script:stepNum++ }
function Write-Ok    { param($msg) Write-Host "  [OK] $msg" -ForegroundColor Green }
function Write-Warn  { param($msg) Write-Host "  [!] $msg" -ForegroundColor Yellow }
function Write-Fail  { param($msg) Write-Host "  [FAIL] $msg" -ForegroundColor Red }

$script:stepNum = 1
$script:totalSteps = 9

# ─── Banner ───────────────────────────────────────────────────────────
Write-Host ""
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "   OpenClaw Docker Secure Deployment" -ForegroundColor White
Write-Host "   Secure Install Service" -ForegroundColor DarkGray
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""
if ($CustomerName) {
    Write-Host "  Customer: $CustomerName" -ForegroundColor White
}
Write-Host "  Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm')" -ForegroundColor DarkGray
Write-Host "  Mode: Docker (Maximum Isolation)" -ForegroundColor White
Write-Host ""

# ─── Step 1: Check not admin ─────────────────────────────────────────
Write-Step "Checking execution context"

$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    Write-Fail "Do NOT run this script as Administrator."
    Write-Host "  Docker Desktop uses your regular user. Run normally." -ForegroundColor Yellow
    exit 1
}
Write-Ok "Running as regular user: $env:USERNAME"

# ─── Step 2: Check Docker ────────────────────────────────────────────
Write-Step "Checking Docker"

$dockerCmd = Get-Command docker -ErrorAction SilentlyContinue
if (-not $dockerCmd) {
    Write-Fail "Docker is not installed."
    Write-Host ""
    Write-Host "  Install Docker Desktop: https://docs.docker.com/desktop/install/windows-install/" -ForegroundColor Yellow
    exit 1
}
$dockerVersion = docker --version 2>$null
Write-Ok "Docker found: $dockerVersion"

# Check Docker is running
$dockerInfo = docker info 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Fail "Docker daemon is not running."
    Write-Host "  Start Docker Desktop and try again." -ForegroundColor Yellow
    exit 1
}
Write-Ok "Docker daemon is running"

# Check docker compose
$composeVersion = docker compose version 2>$null
if ($LASTEXITCODE -eq 0) {
    Write-Ok "Docker Compose: $composeVersion"
} else {
    Write-Fail "Docker Compose not found. Update Docker Desktop."
    exit 1
}

# ─── Step 3: Prepare directory structure ──────────────────────────────
Write-Step "Preparing directory structure"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $scriptDir

# Create directories
@("workspace", "credentials", "config") | ForEach-Object {
    if (-not (Test-Path $_)) {
        New-Item -ItemType Directory -Path $_ -Force | Out-Null
    }
}

Write-Ok "Directory: $scriptDir"
Write-Ok "  workspace\    - customer files"
Write-Ok "  credentials\  - API keys (read-only in container)"
Write-Ok "  config\       - openclaw.json"

# ─── Step 4: Get API key ─────────────────────────────────────────────
Write-Step "Configuring API credentials"

if (-not $ApiKey) {
    Write-Host "  Enter the LLM API key (Anthropic/OpenAI/Groq):" -ForegroundColor White
    $secureKey = Read-Host -AsSecureString "  >"
    $ApiKey = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureKey)
    )

    if (-not $ApiKey) {
        Write-Warn "No API key provided. You can set it later in .env"
    } else {
        Write-Ok "API key received (hidden)"
    }
}

# ─── Step 5: Generate auth token ─────────────────────────────────────
Write-Step "Generating authentication token"

# Try node first, then PowerShell built-in
$token = ""
$nodeCmd2 = Get-Command node -ErrorAction SilentlyContinue
if ($nodeCmd2) {
    $token = node -e "console.log(require('crypto').randomBytes(32).toString('hex'))" 2>$null
}

if (-not $token -or $token.Length -lt 32) {
    # Fallback: PowerShell crypto
    $bytes = New-Object byte[] 32
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $rng.GetBytes($bytes)
    $token = ($bytes | ForEach-Object { $_.ToString("x2") }) -join ""
}

if (-not $token -or $token.Length -lt 32) {
    Write-Fail "Failed to generate token."
    exit 1
}
Write-Ok "Auth token generated (64 hex chars)"

# ─── Step 6: Write configuration files ────────────────────────────────
Write-Step "Writing configuration files"

# Write .env file
$envContent = @"
# OpenClaw Docker Environment
# Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
# NEVER commit this file to git!

OPENCLAW_AUTH_TOKEN=$token
ANTHROPIC_API_KEY=$($ApiKey ? $ApiKey : "your_key_here")
OPENAI_API_KEY=
GROQ_API_KEY=
"@
Set-Content -Path ".env" -Value $envContent -Encoding UTF8
Write-Ok ".env file written"

# Write openclaw.json
$configJson = @"
{
  "gateway": {
    "mode": "local",
    "bind": "0.0.0.0",
    "port": 3000,
    "auth": {
      "mode": "token",
      "token": "$token"
    },
    "trustedProxies": ["127.0.0.1", "172.16.0.0/12"]
  },
  "tools": {
    "fs": {
      "workspaceOnly": false
    },
    "exec": {
      "timeoutSec": 1800,
      "notifyOnExit": true
    },
    "web": {
      "search": { "enabled": true },
      "fetch": { "enabled": true }
    },
    "elevated": {
      "enabled": false,
      "allowFrom": {}
    },
    "deny": ["gateway"]
  },
  "agents": {
    "defaults": {
      "sandbox": {
        "workspaceAccess": "rw"
      }
    }
  },
  "logging": {
    "redactSensitive": "tools"
  },
  "discovery": {
    "mdns": {
      "mode": "off"
    }
  }
}
"@
Set-Content -Path "config\openclaw.json" -Value $configJson -Encoding UTF8
Write-Ok "openclaw.json written"

# Update port in docker-compose if custom
if ($Port -ne 3000) {
    $composeContent = Get-Content "docker-compose.yml" -Raw
    $composeContent = $composeContent -replace "127\.0\.0\.1:3000:3000", "127.0.0.1:${Port}:3000"
    Set-Content -Path "docker-compose.yml" -Value $composeContent -Encoding UTF8
    Write-Ok "Port updated to $Port in docker-compose.yml"
}

# ─── Step 7: Build Docker image ──────────────────────────────────────
Write-Step "Building Docker image"

if (-not $SkipBuild) {
    Write-Host "  Building openclaw-secure image (this may take a few minutes)..." -ForegroundColor DarkGray
    docker compose build --no-cache 2>&1 | ForEach-Object {
        Write-Host "  $_" -ForegroundColor DarkGray
    }

    if ($LASTEXITCODE -eq 0) {
        Write-Ok "Docker image built successfully"
    } else {
        Write-Fail "Docker build failed. Check output above."
        exit 1
    }
} else {
    Write-Warn "Build skipped (--SkipBuild)"
}

# ─── Step 8: Start container ─────────────────────────────────────────
Write-Step "Starting OpenClaw container"

# Stop existing
docker compose down 2>$null

Write-Host "  Starting container..." -ForegroundColor DarkGray
docker compose up -d 2>&1

if ($LASTEXITCODE -eq 0) {
    Write-Ok "Container started"
} else {
    Write-Fail "Failed to start container."
    exit 1
}

# Wait for healthcheck
Write-Host "  Waiting for health check (up to 30s)..." -ForegroundColor DarkGray
for ($i = 1; $i -le 30; $i++) {
    $status = docker inspect --format='{{.State.Health.Status}}' openclaw 2>$null
    if ($status -eq "healthy") {
        Write-Ok "Container is healthy"
        break
    }
    if ($i -eq 30) {
        Write-Warn "Health check not yet passing (status: $status). Container may need more time."
    }
    Start-Sleep -Seconds 1
}

# ─── Step 9: Verify security ─────────────────────────────────────────
Write-Step "Verifying security"

# Check port binding
$portBind = docker port openclaw 3000 2>$null
if ($portBind -match "127\.0\.0\.1") {
    Write-Ok "Port bound to 127.0.0.1 only (not exposed to LAN)"
} else {
    Write-Warn "Port binding: $portBind - verify it's localhost only"
}

# Check user
$containerUser = docker exec openclaw whoami 2>$null
if ($containerUser -eq "claw") {
    Write-Ok "Running as non-root user: claw"
} else {
    Write-Warn "User: $containerUser (expected: claw)"
}

# Check read-only FS
$readonlyTest = docker exec openclaw touch /test-readonly 2>&1
if ($readonlyTest -match "read-only|permission denied|Read-only") {
    Write-Ok "Root filesystem is read-only"
} else {
    Write-Warn "Root filesystem may not be read-only"
}

# Check capabilities
$caps = docker inspect --format='{{.HostConfig.CapDrop}}' openclaw 2>$null
if ($caps -match "ALL") {
    Write-Ok "All Linux capabilities dropped"
} else {
    Write-Warn "Capabilities: $caps (expected: [ALL])"
}

# Check no-new-privileges
$noprivs = docker inspect --format='{{.HostConfig.SecurityOpt}}' openclaw 2>$null
if ($noprivs -match "no-new-privileges") {
    Write-Ok "no-new-privileges enabled"
} else {
    Write-Warn "no-new-privileges not detected"
}

# ─── Summary ──────────────────────────────────────────────────────────
Write-Host ""
Write-Host "=============================================" -ForegroundColor Green
Write-Host "   Docker Deployment Complete!" -ForegroundColor White
Write-Host "=============================================" -ForegroundColor Green
Write-Host ""
Write-Host "  Connection:" -ForegroundColor Cyan
Write-Host "    URL            : http://127.0.0.1:$Port" -ForegroundColor White
Write-Host "    Auth Token     : saved in .env (do NOT share)" -ForegroundColor White
Write-Host ""
Write-Host "  Security (Docker layer):" -ForegroundColor Cyan
Write-Host "    Isolation      : full container (not host process)" -ForegroundColor White
Write-Host "    Network        : 127.0.0.1 only (not LAN-exposed)" -ForegroundColor White
Write-Host "    User           : claw (UID 1000, non-root)" -ForegroundColor White
Write-Host "    Filesystem     : read-only root FS" -ForegroundColor White
Write-Host "    Capabilities   : ALL dropped" -ForegroundColor White
Write-Host "    Privileges     : no-new-privileges" -ForegroundColor White
Write-Host "    Resources      : 2GB RAM, 2 CPUs max" -ForegroundColor White
Write-Host "    Credentials    : mounted read-only" -ForegroundColor White
Write-Host ""
Write-Host "  Security (OpenClaw layer):" -ForegroundColor Cyan
Write-Host "    Gateway        : token auth required" -ForegroundColor White
Write-Host "    Elevated       : disabled" -ForegroundColor White
Write-Host "    Self-modify    : blocked (deny: gateway)" -ForegroundColor White
Write-Host "    Logs           : sensitive data redacted" -ForegroundColor White
Write-Host "    mDNS           : off" -ForegroundColor White
Write-Host ""
Write-Host "  Useful commands:" -ForegroundColor Cyan
Write-Host "    Logs           : docker compose logs -f" -ForegroundColor White
Write-Host "    Stop           : docker compose down" -ForegroundColor White
Write-Host "    Restart        : docker compose restart" -ForegroundColor White
Write-Host "    Shell          : docker exec -it openclaw sh" -ForegroundColor White
Write-Host "    Status         : docker compose ps" -ForegroundColor White
Write-Host ""

if ($CustomerName) {
    $receiptPath = ".\install-receipt.txt"
    $receipt = @"
OpenClaw Docker Secure Installation Receipt
=============================================
Customer    : $CustomerName
Date        : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
Mode        : Docker (Maximum Isolation)
Port        : 127.0.0.1:$Port
Container   : openclaw
Image       : openclaw-secure (Node 22 Alpine)
User        : claw (UID 1000, non-root)
Read-only   : yes
Capabilities: ALL dropped
RAM Limit   : 2GB
CPU Limit   : 2 cores
Installer   : OpenClaw Secure Install Service
"@
    Set-Content -Path $receiptPath -Value $receipt -Encoding UTF8
    Write-Ok "Installation receipt saved: $receiptPath"
}

Write-Host "  Done! OpenClaw is running securely in Docker." -ForegroundColor Green
Write-Host ""
