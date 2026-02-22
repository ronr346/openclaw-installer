#Requires -Version 5.1
<#
.SYNOPSIS
    OpenClaw Docker Post-Deployment Security Verification — Windows
    Run AFTER deploy-openclaw-docker.ps1 to confirm everything is secure.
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
        Write-Host "  [WARN] $name - $detail" -ForegroundColor Yellow
        $script:warn++
    } else {
        Write-Host "  [FAIL] $name - $detail" -ForegroundColor Red
        $script:fail++
    }
}

Write-Host ""
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host "   OpenClaw Docker Security Verification" -ForegroundColor White
Write-Host "=============================================" -ForegroundColor Cyan
Write-Host ""

# ─── Docker checks ───────────────────────────────────────────────────

# 1. Container running
$containerState = docker inspect --format='{{.State.Status}}' openclaw 2>$null
if ($containerState -eq "running") {
    Test-Check "Container is running" "PASS"
} else {
    Test-Check "Container is running" "FAIL" "Status: $containerState"
}

# 2. Health status
$health = docker inspect --format='{{.State.Health.Status}}' openclaw 2>$null
if ($health -eq "healthy") {
    Test-Check "Health check passing" "PASS"
} elseif ($health -eq "starting") {
    Test-Check "Health check passing" "WARN" "Still starting up"
} else {
    Test-Check "Health check passing" "FAIL" "Status: $health"
}

# 3. Port bound to localhost only
$portBind = docker port openclaw 3000 2>$null
if ($portBind -match "^127\.0\.0\.1:") {
    Test-Check "Port bound to 127.0.0.1 only" "PASS"
} elseif ($portBind -match "^0\.0\.0\.0:") {
    Test-Check "Port bound to 127.0.0.1 only" "FAIL" "Bound to 0.0.0.0 — EXPOSED TO LAN!"
} else {
    Test-Check "Port bound to 127.0.0.1 only" "WARN" "Binding: $portBind"
}

# 4. Non-root user
$containerUser = docker exec openclaw whoami 2>$null
$containerUid = docker exec openclaw id -u 2>$null
if ($containerUser -eq "claw" -and $containerUid -eq "1000") {
    Test-Check "Non-root user (claw, UID 1000)" "PASS"
} elseif ($containerUser -eq "root") {
    Test-Check "Non-root user" "FAIL" "Running as root — DANGEROUS"
} else {
    Test-Check "Non-root user" "WARN" "User: $containerUser (UID: $containerUid)"
}

# 5. Read-only root filesystem
$readonlyTest = docker exec openclaw sh -c "touch /test-ro 2>&1" 2>&1
if ($readonlyTest -match "read-only|permission denied|Read-only") {
    Test-Check "Read-only root filesystem" "PASS"
} else {
    Test-Check "Read-only root filesystem" "FAIL" "Root FS appears writable"
}

# 6. Capabilities dropped
$caps = docker inspect --format='{{.HostConfig.CapDrop}}' openclaw 2>$null
if ($caps -match "ALL") {
    Test-Check "All capabilities dropped" "PASS"
} else {
    Test-Check "All capabilities dropped" "FAIL" "CapDrop: $caps"
}

# 7. No new privileges
$secOpt = docker inspect --format='{{.HostConfig.SecurityOpt}}' openclaw 2>$null
if ($secOpt -match "no-new-privileges") {
    Test-Check "no-new-privileges enabled" "PASS"
} else {
    Test-Check "no-new-privileges enabled" "FAIL" "SecurityOpt: $secOpt"
}

# 8. Memory limit
$memLimit = docker inspect --format='{{.HostConfig.Memory}}' openclaw 2>$null
if ($memLimit -and [long]$memLimit -gt 0) {
    $memMB = [math]::Round([long]$memLimit / 1024 / 1024)
    Test-Check "Memory limit set (${memMB}MB)" "PASS"
} else {
    Test-Check "Memory limit set" "WARN" "No memory limit"
}

# 9. CPU limit
$cpuLimit = docker inspect --format='{{.HostConfig.NanoCpus}}' openclaw 2>$null
if ($cpuLimit -and [long]$cpuLimit -gt 0) {
    $cpuCores = [math]::Round([long]$cpuLimit / 1000000000)
    Test-Check "CPU limit set (${cpuCores} cores)" "PASS"
} else {
    Test-Check "CPU limit set" "WARN" "No CPU limit"
}

# 10. Not using host network
$networkMode = docker inspect --format='{{.HostConfig.NetworkMode}}' openclaw 2>$null
if ($networkMode -eq "host") {
    Test-Check "Not using host network" "FAIL" "Host network mode — shares host network stack!"
} else {
    Test-Check "Not using host network" "PASS"
}

# 11. Restart policy
$restart = docker inspect --format='{{.HostConfig.RestartPolicy.Name}}' openclaw 2>$null
if ($restart -eq "unless-stopped" -or $restart -eq "always") {
    Test-Check "Restart policy ($restart)" "PASS"
} else {
    Test-Check "Restart policy" "WARN" "Policy: $restart (recommend: unless-stopped)"
}

# 12. Log rotation
$logDriver = docker inspect --format='{{.HostConfig.LogConfig.Type}}' openclaw 2>$null
$logMax = docker inspect --format='{{index .HostConfig.LogConfig.Config "max-size"}}' openclaw 2>$null
if ($logDriver -eq "json-file" -and $logMax) {
    Test-Check "Log rotation configured (max: $logMax)" "PASS"
} else {
    Test-Check "Log rotation configured" "WARN" "Driver: $logDriver, max-size: $logMax"
}

# ─── OpenClaw config checks ──────────────────────────────────────────

Write-Host ""
Write-Host "  --- OpenClaw Configuration ---" -ForegroundColor Cyan

$configCheck = docker exec openclaw sh -c "cat ~/.openclaw/openclaw.json 2>/dev/null" 2>$null
if (-not $configCheck) {
    Test-Check "Config file exists in container" "FAIL" "openclaw.json not found"
} else {
    Test-Check "Config file exists in container" "PASS"

    $parseResult = docker exec openclaw node -e @"
        const fs = require('fs');
        try {
            const c = JSON.parse(fs.readFileSync('/home/claw/.openclaw/openclaw.json','utf8'));
            const r = [];
            r.push(c.gateway?.auth?.mode === 'token' && (c.gateway?.auth?.token||'').length >= 32 ? 'token:PASS' : 'token:FAIL');
            r.push(c.tools?.elevated?.enabled === false ? 'elevated:PASS' : 'elevated:FAIL');
            r.push((c.tools?.deny||[]).includes('gateway') ? 'deny:PASS' : 'deny:FAIL');
            r.push(c.logging?.redactSensitive ? 'redact:PASS' : 'redact:WARN');
            r.push(c.discovery?.mdns?.mode === 'off' ? 'mdns:PASS' : 'mdns:WARN');
            console.log(r.join(','));
        } catch(e) { console.log('PARSE_ERROR'); }
"@ 2>$null

    if ($parseResult -eq "PARSE_ERROR" -or -not $parseResult) {
        Test-Check "Config parseable" "FAIL" "JSON parse error"
    } else {
        $checks = $parseResult -split ","
        foreach ($item in $checks) {
            $parts = $item -split ":"
            $key = $parts[0]
            $val = $parts[1]
            switch ($key) {
                "token"    { Test-Check "Auth token configured"         $val "Token missing or too short" }
                "elevated" { Test-Check "Elevated permissions disabled" $val "elevated is true — DANGEROUS" }
                "deny"     { Test-Check "Gateway in deny list"          $val "Agent can modify its own config" }
                "redact"   { Test-Check "Log redaction enabled"         $val "Sensitive data may appear in logs" }
                "mdns"     { Test-Check "mDNS discovery off"            $val "mDNS should be off in Docker" }
            }
        }
    }
}

# ─── Summary ──────────────────────────────────────────────────────────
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
    Write-Host "  All checks passed. Docker deployment is fully secure." -ForegroundColor Green
}
Write-Host ""
