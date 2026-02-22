#Requires -Version 5.1
<#
.SYNOPSIS
    OpenClaw Post-Installation Security Verification — Windows
    Run AFTER install-openclaw.ps1 to confirm everything is secure.
#>

$pass = 0
$fail = 0
$warn = 0

function Test-Check {
    param($name, $result, $detail)
    if ($result -eq "PASS") {
        Write-Host "  [PASS] $name" -ForegroundColor Green
        $script:pass++
    } elseif ($result -eq "WARN") {
        Write-Host "  [WARN] $name — $detail" -ForegroundColor Yellow
        $script:warn++
    } else {
        Write-Host "  [FAIL] $name — $detail" -ForegroundColor Red
        $script:fail++
    }
}

Write-Host ""
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "   OpenClaw Security Verification" -ForegroundColor White
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

# 1. OpenClaw installed
$oc = Get-Command openclaw -ErrorAction SilentlyContinue
if ($oc) { Test-Check "OpenClaw installed" "PASS" }
else     { Test-Check "OpenClaw installed" "FAIL" "openclaw not found in PATH" }

# 2. Config exists
$configPath = Join-Path $env:USERPROFILE ".openclaw\openclaw.json"
if (Test-Path $configPath) {
    Test-Check "Config file exists" "PASS"

    # 3. Parse config
    try {
        $config = Get-Content $configPath -Raw | ConvertFrom-Json

        # 4. Gateway bind
        if ($config.gateway.bind -eq "loopback") {
            Test-Check "Gateway bind = loopback" "PASS"
        } else {
            Test-Check "Gateway bind = loopback" "FAIL" "bind is '$($config.gateway.bind)' — DANGEROUS"
        }

        # 5. Auth token
        if ($config.gateway.auth.mode -eq "token" -and $config.gateway.auth.token.Length -ge 32) {
            Test-Check "Auth token configured" "PASS"
        } else {
            Test-Check "Auth token configured" "FAIL" "Token missing or too short"
        }

        # 6. Elevated disabled
        if ($config.tools.elevated.enabled -eq $false) {
            Test-Check "Elevated permissions disabled" "PASS"
        } else {
            Test-Check "Elevated permissions disabled" "FAIL" "elevated.enabled is true — DANGEROUS"
        }

        # 7. Gateway in deny list
        if ($config.tools.deny -contains "gateway") {
            Test-Check "Gateway in deny list" "PASS"
        } else {
            Test-Check "Gateway in deny list" "FAIL" "Agent can modify its own config"
        }

        # 8. Sensitive redaction
        if ($config.logging.redactSensitive) {
            Test-Check "Log redaction enabled" "PASS"
        } else {
            Test-Check "Log redaction enabled" "WARN" "Sensitive data may appear in logs"
        }

        # 9. mDNS minimal
        if ($config.discovery.mdns.mode -eq "minimal") {
            Test-Check "mDNS discovery minimal" "PASS"
        } else {
            Test-Check "mDNS discovery minimal" "WARN" "mDNS not set to minimal"
        }
    } catch {
        Test-Check "Config parseable" "FAIL" "JSON parse error: $_"
    }
} else {
    Test-Check "Config file exists" "FAIL" "$configPath not found"
}

# 10. File permissions — check that .openclaw is not accessible by Everyone
$openclawDir = Join-Path $env:USERPROFILE ".openclaw"
if (Test-Path $openclawDir) {
    $acl = Get-Acl $openclawDir
    $everyoneRules = $acl.Access | Where-Object { $_.IdentityReference -match "Everyone|BUILTIN\\Users" }
    if ($everyoneRules) {
        Test-Check "Directory permissions locked" "WARN" "Others may have access — run icacls to fix"
    } else {
        Test-Check "Directory permissions locked" "PASS"
    }
} else {
    Test-Check "Directory permissions locked" "FAIL" ".openclaw directory missing"
}

# 11. Not running as admin
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { Test-Check "Not running as Administrator" "PASS" }
else               { Test-Check "Not running as Administrator" "WARN" "Running as admin is not recommended" }

# Summary
Write-Host ""
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "  Results: $pass PASS, $warn WARN, $fail FAIL" -ForegroundColor White
Write-Host "=============================================" -ForegroundColor Cyan

if ($fail -gt 0) {
    Write-Host ""
    Write-Host "  CRITICAL ISSUES FOUND — fix before handing off to customer." -ForegroundColor Red
} elseif ($warn -gt 0) {
    Write-Host ""
    Write-Host "  Minor warnings — review above." -ForegroundColor Yellow
} else {
    Write-Host ""
    Write-Host "  All checks passed. Installation is secure." -ForegroundColor Green
}
Write-Host ""
