#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════════
#  OpenClaw Secure Installer — macOS Edition
#  By: OpenClaw Secure Install Service
#
#  Usage:  chmod +x install-openclaw.sh && ./install-openclaw.sh
#  Flags:  --skip-node-check   Skip Node.js version check
#          --skip-onboarding   Skip interactive onboarding wizard
#          --customer "Name"   Record customer name in receipt
# ═══════════════════════════════════════════════════════════════════════

set -euo pipefail

# ─── Parse args ───────────────────────────────────────────────────────
SKIP_NODE=false
SKIP_ONBOARD=false
CUSTOMER_NAME=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --skip-node-check)  SKIP_NODE=true; shift ;;
        --skip-onboarding)  SKIP_ONBOARD=true; shift ;;
        --customer)         CUSTOMER_NAME="$2"; shift 2 ;;
        *)                  echo "Unknown flag: $1"; exit 1 ;;
    esac
done

# ─── Colors ───────────────────────────────────────────────────────────
CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
GRAY='\033[0;90m'
WHITE='\033[1;37m'
NC='\033[0m'

STEP=1
TOTAL=8

step()  { echo -e "\n${CYAN}[$STEP/$TOTAL] $1${NC}"; STEP=$((STEP+1)); }
ok()    { echo -e "  ${GREEN}[OK]${NC} $1"; }
warn()  { echo -e "  ${YELLOW}[!]${NC} $1"; }
fail()  { echo -e "  ${RED}[FAIL]${NC} $1"; }

# ─── Banner ───────────────────────────────────────────────────────────
echo ""
echo -e "${CYAN}=============================================${NC}"
echo -e "${WHITE}   OpenClaw Secure Installer — macOS${NC}"
echo -e "${GRAY}   Secure Install Service${NC}"
echo -e "${CYAN}=============================================${NC}"
echo ""
if [[ -n "$CUSTOMER_NAME" ]]; then
    echo -e "  Customer: ${WHITE}$CUSTOMER_NAME${NC}"
fi
echo -e "  Date: ${GRAY}$(date '+%Y-%m-%d %H:%M')${NC}"
echo ""

# ─── Step 1: Check not running as root ────────────────────────────────
step "Checking execution context"

if [[ $EUID -eq 0 ]]; then
    fail "Do NOT run this script as root / sudo!"
    fail "OpenClaw should run under your regular user account for security."
    echo ""
    echo -e "  ${YELLOW}Run without sudo:  ./install-openclaw.sh${NC}"
    exit 1
fi
ok "Running as regular user: $(whoami)"

# ─── Step 2: Check Node.js ───────────────────────────────────────────
step "Checking Node.js"

if [[ "$SKIP_NODE" == false ]]; then
    if ! command -v node &>/dev/null; then
        fail "Node.js is not installed."
        echo ""
        echo -e "  ${YELLOW}Install via Homebrew:  brew install node@22${NC}"
        echo -e "  ${YELLOW}Or via nvm:${NC}"
        echo -e "  ${YELLOW}  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.0/install.sh | bash${NC}"
        echo -e "  ${YELLOW}  nvm install 22${NC}"
        exit 1
    fi

    NODE_VERSION=$(node --version | sed 's/^v//')
    NODE_MAJOR=$(echo "$NODE_VERSION" | cut -d. -f1)

    if [[ "$NODE_MAJOR" -lt 22 ]]; then
        fail "Node.js version $NODE_VERSION is too old (need 22+)."
        echo ""
        echo -e "  ${YELLOW}Upgrade:  brew upgrade node  OR  nvm install 22${NC}"
        exit 1
    fi
    ok "Node.js v$NODE_VERSION"

    NPM_VERSION=$(npm --version 2>/dev/null || true)
    if [[ -z "$NPM_VERSION" ]]; then
        fail "npm not found. Reinstall Node.js."
        exit 1
    fi
    ok "npm v$NPM_VERSION"
else
    warn "Node.js check skipped (--skip-node-check)"
fi

# ─── Step 3: Install OpenClaw ────────────────────────────────────────
step "Installing OpenClaw"

echo -e "  ${GRAY}Installing openclaw@latest globally...${NC}"
INSTALL_OUTPUT=$(npm install -g openclaw@latest 2>&1) || {
    # Check for node-gyp error
    if echo "$INSTALL_OUTPUT" | grep -qi "gyp ERR\|node-gyp"; then
        warn "node-gyp error detected — retrying with --ignore-scripts"
        INSTALL_OUTPUT=$(npm install -g --ignore-scripts openclaw@latest 2>&1) || {
            fail "Installation failed even with --ignore-scripts."
            echo "$INSTALL_OUTPUT"
            exit 1
        }
        ok "OpenClaw installed (--ignore-scripts, Discord voice disabled)"
    else
        fail "npm install failed:"
        echo "$INSTALL_OUTPUT"
        exit 1
    fi
}

if echo "$INSTALL_OUTPUT" | grep -qi "added\|up to date"; then
    ok "OpenClaw installed successfully"
fi

# Verify
OC_VERSION=$(openclaw --version 2>/dev/null || true)
if [[ -z "$OC_VERSION" ]]; then
    fail "openclaw command not found after install. Check your PATH."
    exit 1
fi
ok "OpenClaw version: $OC_VERSION"

# ─── Step 4: Generate secure token ──────────────────────────────────
step "Generating secure authentication token"

TOKEN=$(node -e "console.log(require('crypto').randomBytes(32).toString('hex'))" 2>/dev/null)
if [[ -z "$TOKEN" || ${#TOKEN} -lt 32 ]]; then
    fail "Failed to generate token."
    exit 1
fi
ok "Token generated (64 hex chars)"

# ─── Step 5: Create secure configuration ─────────────────────────────
step "Creating secure configuration"

OPENCLAW_DIR="$HOME/.openclaw"
CONFIG_PATH="$OPENCLAW_DIR/openclaw.json"

mkdir -p "$OPENCLAW_DIR"
mkdir -p "$OPENCLAW_DIR/credentials"

cat > "$CONFIG_PATH" << JSONEOF
{
  "gateway": {
    "mode": "local",
    "bind": "loopback",
    "auth": {
      "mode": "token",
      "token": "$TOKEN"
    },
    "trustedProxies": ["127.0.0.1"]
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
      "mode": "minimal"
    }
  }
}
JSONEOF

ok "Configuration written to $CONFIG_PATH"

# ─── Step 6: Lock file permissions ────────────────────────────────────
step "Locking file permissions"

chmod 700 "$OPENCLAW_DIR"
chmod 600 "$CONFIG_PATH"
chmod 700 "$OPENCLAW_DIR/credentials"

ok "Permissions set:"
ok "  $OPENCLAW_DIR         → 700 (owner only)"
ok "  $CONFIG_PATH          → 600 (owner read/write)"
ok "  $OPENCLAW_DIR/credentials → 700 (owner only)"

# ─── Step 7: Onboarding ──────────────────────────────────────────────
step "Running onboarding"

if [[ "$SKIP_ONBOARD" == false ]]; then
    echo -e "  ${GRAY}Starting OpenClaw onboarding wizard...${NC}"
    echo -e "  ${GRAY}The wizard will ask about: LLM model, API key, channels, daemon.${NC}"
    echo ""
    openclaw onboard --install-daemon || {
        warn "Onboarding exited with errors. Re-run later: openclaw onboard --install-daemon"
    }
    ok "Onboarding complete"
else
    warn "Onboarding skipped (--skip-onboarding). Run manually: openclaw onboard --install-daemon"
fi

# ─── Step 8: Security audit ──────────────────────────────────────────
step "Running security audit"

echo -e "  ${GRAY}Running openclaw doctor...${NC}"
openclaw doctor 2>/dev/null || true

echo ""
echo -e "  ${GRAY}Running deep security audit...${NC}"
AUDIT_OUTPUT=$(openclaw security audit --deep 2>&1) || true
echo "$AUDIT_OUTPUT"

if echo "$AUDIT_OUTPUT" | grep -q "0 critical"; then
    ok "Security audit passed: 0 critical issues"
else
    warn "Security audit found issues. Review output above."
fi

# ─── Summary ──────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}=============================================${NC}"
echo -e "${WHITE}   Installation Complete!${NC}"
echo -e "${GREEN}=============================================${NC}"
echo ""
echo -e "  OpenClaw version : ${WHITE}$OC_VERSION${NC}"
echo -e "  Config location  : ${WHITE}$CONFIG_PATH${NC}"
echo -e "  Token            : ${WHITE}saved in config (do NOT share)${NC}"
echo ""
echo -e "  ${CYAN}Security summary:${NC}"
echo -e "    Gateway        : ${WHITE}loopback only (localhost)${NC}"
echo -e "    Auth           : ${WHITE}token required${NC}"
echo -e "    Elevated       : ${WHITE}disabled${NC}"
echo -e "    Self-modify    : ${WHITE}blocked (deny: gateway)${NC}"
echo -e "    Logs           : ${WHITE}sensitive data redacted${NC}"
echo -e "    Network        : ${WHITE}minimal mDNS discovery${NC}"
echo -e "    Permissions    : ${WHITE}$(whoami) only${NC}"
echo ""

if [[ -n "$CUSTOMER_NAME" ]]; then
    RECEIPT_PATH="$OPENCLAW_DIR/install-receipt.txt"
    cat > "$RECEIPT_PATH" << EOF
OpenClaw Secure Installation Receipt
=====================================
Customer    : $CUSTOMER_NAME
Date        : $(date '+%Y-%m-%d %H:%M:%S')
Version     : $OC_VERSION
Node.js     : $(node --version)
npm         : $(npm --version)
Config      : $CONFIG_PATH
Installer   : OpenClaw Secure Install Service
EOF
    chmod 600 "$RECEIPT_PATH"
    ok "Installation receipt saved: $RECEIPT_PATH"
fi

echo -e "  ${GREEN}Done! The agent is ready to use.${NC}"
echo ""
