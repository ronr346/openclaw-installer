#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════════
#  OpenClaw Docker Post-Deployment Security Verification
#  Run AFTER deploy-openclaw-docker.sh to confirm everything is secure.
# ═══════════════════════════════════════════════════════════════════════

set -uo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m'

PASS=0
FAIL=0
WARN=0

check() {
    local name="$1" result="$2" detail="${3:-}"
    if [[ "$result" == "PASS" ]]; then
        echo -e "  ${GREEN}[PASS]${NC} $name"
        PASS=$((PASS+1))
    elif [[ "$result" == "WARN" ]]; then
        echo -e "  ${YELLOW}[WARN]${NC} $name — $detail"
        WARN=$((WARN+1))
    else
        echo -e "  ${RED}[FAIL]${NC} $name — $detail"
        FAIL=$((FAIL+1))
    fi
}

echo ""
echo -e "${CYAN}=============================================${NC}"
echo -e "${WHITE}   OpenClaw Docker Security Verification${NC}"
echo -e "${CYAN}=============================================${NC}"
echo ""

# ─── Docker checks ───────────────────────────────────────────────────

# 1. Container running
CONTAINER_STATE=$(docker inspect --format='{{.State.Status}}' openclaw 2>/dev/null || echo "not_found")
if [[ "$CONTAINER_STATE" == "running" ]]; then
    check "Container is running" "PASS"
else
    check "Container is running" "FAIL" "Status: $CONTAINER_STATE"
fi

# 2. Health status
HEALTH=$(docker inspect --format='{{.State.Health.Status}}' openclaw 2>/dev/null || echo "unknown")
if [[ "$HEALTH" == "healthy" ]]; then
    check "Health check passing" "PASS"
elif [[ "$HEALTH" == "starting" ]]; then
    check "Health check passing" "WARN" "Still starting up"
else
    check "Health check passing" "FAIL" "Status: $HEALTH"
fi

# 3. Port bound to localhost only
PORT_BIND=$(docker port openclaw 3000 2>/dev/null || echo "none")
if echo "$PORT_BIND" | grep -q "^127\.0\.0\.1:"; then
    check "Port bound to 127.0.0.1 only" "PASS"
elif echo "$PORT_BIND" | grep -q "^0\.0\.0\.0:"; then
    check "Port bound to 127.0.0.1 only" "FAIL" "Bound to 0.0.0.0 — EXPOSED TO LAN!"
else
    check "Port bound to 127.0.0.1 only" "WARN" "Binding: $PORT_BIND"
fi

# 4. Non-root user
CONTAINER_USER=$(docker exec openclaw whoami 2>/dev/null || echo "unknown")
CONTAINER_UID=$(docker exec openclaw id -u 2>/dev/null || echo "unknown")
if [[ "$CONTAINER_USER" == "claw" && "$CONTAINER_UID" == "1000" ]]; then
    check "Non-root user (claw, UID 1000)" "PASS"
elif [[ "$CONTAINER_USER" == "root" ]]; then
    check "Non-root user" "FAIL" "Running as root — DANGEROUS"
else
    check "Non-root user" "WARN" "User: $CONTAINER_USER (UID: $CONTAINER_UID)"
fi

# 5. Read-only root filesystem
READONLY_TEST=$(docker exec openclaw sh -c "touch /test-ro 2>&1" 2>&1 || true)
if echo "$READONLY_TEST" | grep -qi "read-only\|permission denied"; then
    check "Read-only root filesystem" "PASS"
else
    check "Read-only root filesystem" "FAIL" "Root FS appears writable"
fi

# 6. Capabilities dropped
CAPS=$(docker inspect --format='{{.HostConfig.CapDrop}}' openclaw 2>/dev/null || echo "[]")
if echo "$CAPS" | grep -qi "ALL"; then
    check "All capabilities dropped" "PASS"
else
    check "All capabilities dropped" "FAIL" "CapDrop: $CAPS"
fi

# 7. No new privileges
SEC_OPT=$(docker inspect --format='{{.HostConfig.SecurityOpt}}' openclaw 2>/dev/null || echo "[]")
if echo "$SEC_OPT" | grep -qi "no-new-privileges"; then
    check "no-new-privileges enabled" "PASS"
else
    check "no-new-privileges enabled" "FAIL" "SecurityOpt: $SEC_OPT"
fi

# 8. Memory limit
MEM_LIMIT=$(docker inspect --format='{{.HostConfig.Memory}}' openclaw 2>/dev/null || echo "0")
if [[ "$MEM_LIMIT" -gt 0 ]]; then
    MEM_MB=$((MEM_LIMIT / 1024 / 1024))
    check "Memory limit set (${MEM_MB}MB)" "PASS"
else
    check "Memory limit set" "WARN" "No memory limit — container can use all host RAM"
fi

# 9. CPU limit
CPU_LIMIT=$(docker inspect --format='{{.HostConfig.NanoCpus}}' openclaw 2>/dev/null || echo "0")
if [[ "$CPU_LIMIT" -gt 0 ]]; then
    CPU_CORES=$((CPU_LIMIT / 1000000000))
    check "CPU limit set (${CPU_CORES} cores)" "PASS"
else
    check "CPU limit set" "WARN" "No CPU limit"
fi

# 10. Not using host network
NETWORK_MODE=$(docker inspect --format='{{.HostConfig.NetworkMode}}' openclaw 2>/dev/null || echo "unknown")
if [[ "$NETWORK_MODE" == "host" ]]; then
    check "Not using host network" "FAIL" "Host network mode — container shares host network stack!"
else
    check "Not using host network" "PASS"
fi

# 11. Restart policy
RESTART=$(docker inspect --format='{{.HostConfig.RestartPolicy.Name}}' openclaw 2>/dev/null || echo "unknown")
if [[ "$RESTART" == "unless-stopped" || "$RESTART" == "always" ]]; then
    check "Restart policy ($RESTART)" "PASS"
else
    check "Restart policy" "WARN" "Policy: $RESTART (recommend: unless-stopped)"
fi

# 12. Log rotation
LOG_DRIVER=$(docker inspect --format='{{.HostConfig.LogConfig.Type}}' openclaw 2>/dev/null || echo "unknown")
LOG_MAX=$(docker inspect --format='{{index .HostConfig.LogConfig.Config "max-size"}}' openclaw 2>/dev/null || echo "")
if [[ "$LOG_DRIVER" == "json-file" && -n "$LOG_MAX" ]]; then
    check "Log rotation configured (max: $LOG_MAX)" "PASS"
else
    check "Log rotation configured" "WARN" "Driver: $LOG_DRIVER, max-size: ${LOG_MAX:-not set}"
fi

# ─── OpenClaw config checks ──────────────────────────────────────────

echo ""
echo -e "${CYAN}  --- OpenClaw Configuration ---${NC}"

CONFIG_CHECK=$(docker exec openclaw sh -c 'cat ~/.openclaw/openclaw.json 2>/dev/null' || echo "NOT_FOUND")
if [[ "$CONFIG_CHECK" == "NOT_FOUND" ]]; then
    check "Config file exists in container" "FAIL" "openclaw.json not found"
else
    check "Config file exists in container" "PASS"

    # Parse config with node inside the container
    PARSE_RESULT=$(docker exec openclaw node -e "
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
    " 2>/dev/null || echo "PARSE_ERROR")

    if [[ "$PARSE_RESULT" == "PARSE_ERROR" ]]; then
        check "Config parseable" "FAIL" "JSON parse error"
    else
        IFS=',' read -ra CHECKS <<< "$PARSE_RESULT"
        for item in "${CHECKS[@]}"; do
            key="${item%%:*}"
            val="${item##*:}"
            case "$key" in
                token)    check "Auth token configured"         "$val" "Token missing or too short" ;;
                elevated) check "Elevated permissions disabled" "$val" "elevated is true — DANGEROUS" ;;
                deny)     check "Gateway in deny list"          "$val" "Agent can modify its own config" ;;
                redact)   check "Log redaction enabled"         "$val" "Sensitive data may appear in logs" ;;
                mdns)     check "mDNS discovery off"            "$val" "mDNS should be off in Docker" ;;
            esac
        done
    fi
fi

# ─── Summary ──────────────────────────────────────────────────────────
echo ""
echo -e "${CYAN}=============================================${NC}"
echo -e "${WHITE}  Results: $PASS PASS, $WARN WARN, $FAIL FAIL${NC}"
echo -e "${CYAN}=============================================${NC}"

if [[ $FAIL -gt 0 ]]; then
    echo ""
    echo -e "  ${RED}CRITICAL ISSUES FOUND — fix before handing off to customer.${NC}"
    exit 1
elif [[ $WARN -gt 0 ]]; then
    echo ""
    echo -e "  ${YELLOW}Minor warnings — review above.${NC}"
else
    echo ""
    echo -e "  ${GREEN}All checks passed. Docker deployment is fully secure.${NC}"
fi
echo ""
