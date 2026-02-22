#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════════
#  OpenClaw Post-Installation Security Verification — macOS
#  Run AFTER install-openclaw.sh to confirm everything is secure.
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
echo -e "${WHITE}   OpenClaw Security Verification${NC}"
echo -e "${CYAN}=============================================${NC}"
echo ""

# 1. OpenClaw installed
if command -v openclaw &>/dev/null; then
    check "OpenClaw installed" "PASS"
else
    check "OpenClaw installed" "FAIL" "openclaw not found in PATH"
fi

# 2. Config exists
CONFIG_PATH="$HOME/.openclaw/openclaw.json"
if [[ -f "$CONFIG_PATH" ]]; then
    check "Config file exists" "PASS"

    # Need jq or node to parse — use node since it's guaranteed
    PARSE_RESULT=$(node -e "
        const fs = require('fs');
        try {
            const c = JSON.parse(fs.readFileSync('$CONFIG_PATH','utf8'));
            const results = [];

            // Gateway bind
            results.push(c.gateway?.bind === 'loopback' ? 'bind:PASS' : 'bind:FAIL');

            // Auth token
            const tok = c.gateway?.auth?.token || '';
            results.push(c.gateway?.auth?.mode === 'token' && tok.length >= 32 ? 'token:PASS' : 'token:FAIL');

            // Elevated
            results.push(c.tools?.elevated?.enabled === false ? 'elevated:PASS' : 'elevated:FAIL');

            // Deny gateway
            const deny = c.tools?.deny || [];
            results.push(deny.includes('gateway') ? 'deny:PASS' : 'deny:FAIL');

            // Redact
            results.push(c.logging?.redactSensitive ? 'redact:PASS' : 'redact:WARN');

            // mDNS
            results.push(c.discovery?.mdns?.mode === 'minimal' ? 'mdns:PASS' : 'mdns:WARN');

            console.log(results.join(','));
        } catch(e) {
            console.log('PARSE_ERROR');
        }
    " 2>/dev/null)

    if [[ "$PARSE_RESULT" == "PARSE_ERROR" ]]; then
        check "Config parseable" "FAIL" "JSON parse error"
    else
        IFS=',' read -ra CHECKS <<< "$PARSE_RESULT"
        for item in "${CHECKS[@]}"; do
            key="${item%%:*}"
            val="${item##*:}"
            case "$key" in
                bind)     check "Gateway bind = loopback"       "$val" "bind is not loopback — DANGEROUS" ;;
                token)    check "Auth token configured"         "$val" "Token missing or too short" ;;
                elevated) check "Elevated permissions disabled" "$val" "elevated.enabled is true — DANGEROUS" ;;
                deny)     check "Gateway in deny list"          "$val" "Agent can modify its own config" ;;
                redact)   check "Log redaction enabled"         "$val" "Sensitive data may appear in logs" ;;
                mdns)     check "mDNS discovery minimal"        "$val" "mDNS not set to minimal" ;;
            esac
        done
    fi
else
    check "Config file exists" "FAIL" "$CONFIG_PATH not found"
fi

# File permissions
OPENCLAW_DIR="$HOME/.openclaw"
if [[ -d "$OPENCLAW_DIR" ]]; then
    DIR_PERMS=$(stat -f "%Lp" "$OPENCLAW_DIR" 2>/dev/null || stat -c "%a" "$OPENCLAW_DIR" 2>/dev/null)
    if [[ "$DIR_PERMS" == "700" ]]; then
        check "Directory permissions (700)" "PASS"
    else
        check "Directory permissions (700)" "WARN" "Current: $DIR_PERMS — should be 700"
    fi

    if [[ -f "$CONFIG_PATH" ]]; then
        FILE_PERMS=$(stat -f "%Lp" "$CONFIG_PATH" 2>/dev/null || stat -c "%a" "$CONFIG_PATH" 2>/dev/null)
        if [[ "$FILE_PERMS" == "600" ]]; then
            check "Config file permissions (600)" "PASS"
        else
            check "Config file permissions (600)" "WARN" "Current: $FILE_PERMS — should be 600"
        fi
    fi
else
    check "Directory permissions" "FAIL" ".openclaw directory missing"
fi

# Not root
if [[ $EUID -ne 0 ]]; then
    check "Not running as root" "PASS"
else
    check "Not running as root" "WARN" "Running as root is not recommended"
fi

# Summary
echo ""
echo -e "${CYAN}=============================================${NC}"
echo -e "${WHITE}  Results: $PASS PASS, $WARN WARN, $FAIL FAIL${NC}"
echo -e "${CYAN}=============================================${NC}"

if [[ $FAIL -gt 0 ]]; then
    echo ""
    echo -e "  ${RED}CRITICAL ISSUES FOUND — fix before handing off to customer.${NC}"
elif [[ $WARN -gt 0 ]]; then
    echo ""
    echo -e "  ${YELLOW}Minor warnings — review above.${NC}"
else
    echo ""
    echo -e "  ${GREEN}All checks passed. Installation is secure.${NC}"
fi
echo ""
