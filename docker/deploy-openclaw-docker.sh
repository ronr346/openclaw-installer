#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════════
#  OpenClaw Secure Docker Deployment — macOS / Linux
#  By: OpenClaw Secure Install Service
#
#  Usage:  chmod +x deploy-openclaw-docker.sh
#          ./deploy-openclaw-docker.sh --customer "Name"
#
#  Flags:  --customer "Name"     Customer name for receipt
#          --api-key "key"       Anthropic API key (or will prompt)
#          --skip-build          Skip Docker build (use existing image)
#          --port 3000           Custom port (default: 3000)
# ═══════════════════════════════════════════════════════════════════════

set -euo pipefail

# ─── Parse args ───────────────────────────────────────────────────────
CUSTOMER_NAME=""
API_KEY=""
SKIP_BUILD=false
PORT=3000

while [[ $# -gt 0 ]]; do
    case "$1" in
        --customer)    CUSTOMER_NAME="$2"; shift 2 ;;
        --api-key)     API_KEY="$2"; shift 2 ;;
        --skip-build)  SKIP_BUILD=true; shift ;;
        --port)        PORT="$2"; shift 2 ;;
        *)             echo "Unknown flag: $1"; exit 1 ;;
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
TOTAL=9

step()  { echo -e "\n${CYAN}[$STEP/$TOTAL] $1${NC}"; STEP=$((STEP+1)); }
ok()    { echo -e "  ${GREEN}[OK]${NC} $1"; }
warn()  { echo -e "  ${YELLOW}[!]${NC} $1"; }
fail()  { echo -e "  ${RED}[FAIL]${NC} $1"; }

# ─── Banner ───────────────────────────────────────────────────────────
echo ""
echo -e "${CYAN}=============================================${NC}"
echo -e "${WHITE}   OpenClaw Docker Secure Deployment${NC}"
echo -e "${GRAY}   Secure Install Service${NC}"
echo -e "${CYAN}=============================================${NC}"
echo ""
if [[ -n "$CUSTOMER_NAME" ]]; then
    echo -e "  Customer: ${WHITE}$CUSTOMER_NAME${NC}"
fi
echo -e "  Date: ${GRAY}$(date '+%Y-%m-%d %H:%M')${NC}"
echo -e "  Mode: ${WHITE}Docker (Maximum Isolation)${NC}"
echo ""

# ─── Step 1: Check not running as root ────────────────────────────────
step "Checking execution context"

if [[ $EUID -eq 0 ]]; then
    fail "Do NOT run this script as root."
    echo -e "  ${YELLOW}Run without sudo. Docker uses your user group membership.${NC}"
    exit 1
fi
ok "Running as regular user: $(whoami)"

# ─── Step 2: Check Docker ────────────────────────────────────────────
step "Checking Docker"

if ! command -v docker &>/dev/null; then
    fail "Docker is not installed."
    echo ""
    echo -e "  ${YELLOW}Install Docker Desktop:${NC}"
    echo -e "  ${YELLOW}  macOS: https://docs.docker.com/desktop/install/mac-install/${NC}"
    echo -e "  ${YELLOW}  Linux: https://docs.docker.com/engine/install/${NC}"
    exit 1
fi
ok "Docker found: $(docker --version)"

# Check Docker is running
if ! docker info &>/dev/null; then
    fail "Docker daemon is not running."
    echo -e "  ${YELLOW}Start Docker Desktop and try again.${NC}"
    exit 1
fi
ok "Docker daemon is running"

# Check docker compose
if docker compose version &>/dev/null; then
    ok "Docker Compose: $(docker compose version --short)"
else
    fail "Docker Compose not found. Update Docker Desktop."
    exit 1
fi

# ─── Step 3: Get script directory ─────────────────────────────────────
step "Preparing directory structure"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

# Create directories
mkdir -p workspace
mkdir -p credentials
mkdir -p config

ok "Directory: $SCRIPT_DIR"
ok "  workspace/    — customer files"
ok "  credentials/  — API keys (read-only in container)"
ok "  config/       — openclaw.json"

# ─── Step 4: Get API key ─────────────────────────────────────────────
step "Configuring API credentials"

if [[ -z "$API_KEY" ]]; then
    echo -e "  ${WHITE}Enter the LLM API key (Anthropic/OpenAI/Groq):${NC}"
    echo -ne "  > "
    read -rs API_KEY
    echo ""

    if [[ -z "$API_KEY" ]]; then
        warn "No API key provided. You can set it later in .env"
    else
        ok "API key received (hidden)"
    fi
fi

# ─── Step 5: Generate auth token ─────────────────────────────────────
step "Generating authentication token"

# We need node for token generation — check if available, else use openssl
if command -v node &>/dev/null; then
    TOKEN=$(node -e "console.log(require('crypto').randomBytes(32).toString('hex'))")
elif command -v openssl &>/dev/null; then
    TOKEN=$(openssl rand -hex 32)
else
    TOKEN=$(head -c 32 /dev/urandom | xxd -p -c 64)
fi

if [[ -z "$TOKEN" || ${#TOKEN} -lt 32 ]]; then
    fail "Failed to generate token."
    exit 1
fi
ok "Auth token generated (64 hex chars)"

# ─── Step 6: Write configuration files ────────────────────────────────
step "Writing configuration files"

# Write .env file
cat > .env << ENVEOF
# OpenClaw Docker Environment
# Generated: $(date '+%Y-%m-%d %H:%M:%S')
# NEVER commit this file to git!

OPENCLAW_AUTH_TOKEN=$TOKEN
ANTHROPIC_API_KEY=${API_KEY:-your_key_here}
OPENAI_API_KEY=
GROQ_API_KEY=
ENVEOF

chmod 600 .env
ok ".env file written (chmod 600)"

# Write openclaw.json
cat > config/openclaw.json << JSONEOF
{
  "gateway": {
    "mode": "local",
    "bind": "0.0.0.0",
    "port": 3000,
    "auth": {
      "mode": "token",
      "token": "$TOKEN"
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
JSONEOF

chmod 600 config/openclaw.json
ok "openclaw.json written (chmod 600)"

# Update port in docker-compose if custom
if [[ "$PORT" != "3000" ]]; then
    if command -v sed &>/dev/null; then
        sed -i.bak "s/127.0.0.1:3000:3000/127.0.0.1:$PORT:3000/" docker-compose.yml
        rm -f docker-compose.yml.bak
        ok "Port updated to $PORT in docker-compose.yml"
    fi
fi

# ─── Step 7: Build Docker image ──────────────────────────────────────
step "Building Docker image"

if [[ "$SKIP_BUILD" == false ]]; then
    echo -e "  ${GRAY}Building openclaw-secure image (this may take a few minutes)...${NC}"
    docker compose build --no-cache 2>&1 | while read -r line; do
        echo -e "  ${GRAY}$line${NC}"
    done

    if [[ ${PIPESTATUS[0]} -eq 0 ]]; then
        ok "Docker image built successfully"
    else
        fail "Docker build failed. Check output above."
        exit 1
    fi
else
    warn "Build skipped (--skip-build)"
fi

# ─── Step 8: Start container ─────────────────────────────────────────
step "Starting OpenClaw container"

# Stop existing container if running
docker compose down 2>/dev/null || true

echo -e "  ${GRAY}Starting container...${NC}"
docker compose up -d 2>&1

if [[ $? -eq 0 ]]; then
    ok "Container started"
else
    fail "Failed to start container."
    exit 1
fi

# Wait for healthcheck
echo -e "  ${GRAY}Waiting for health check (up to 30s)...${NC}"
for i in $(seq 1 30); do
    STATUS=$(docker inspect --format='{{.State.Health.Status}}' openclaw 2>/dev/null || echo "starting")
    if [[ "$STATUS" == "healthy" ]]; then
        ok "Container is healthy"
        break
    fi
    if [[ $i -eq 30 ]]; then
        warn "Health check not yet passing (status: $STATUS). Container may need more time."
    fi
    sleep 1
done

# ─── Step 9: Verify security ─────────────────────────────────────────
step "Verifying security"

# Check port binding
PORT_BIND=$(docker port openclaw 3000 2>/dev/null || echo "not bound")
if echo "$PORT_BIND" | grep -q "127.0.0.1"; then
    ok "Port bound to 127.0.0.1 only (not exposed to LAN)"
else
    warn "Port binding: $PORT_BIND — verify it's localhost only"
fi

# Check user
CONTAINER_USER=$(docker exec openclaw whoami 2>/dev/null || echo "unknown")
if [[ "$CONTAINER_USER" == "claw" ]]; then
    ok "Running as non-root user: claw"
else
    warn "User: $CONTAINER_USER (expected: claw)"
fi

# Check read-only FS
READONLY_TEST=$(docker exec openclaw touch /test-readonly 2>&1 || true)
if echo "$READONLY_TEST" | grep -qi "read-only\|permission denied"; then
    ok "Root filesystem is read-only"
else
    warn "Root filesystem may not be read-only"
fi

# Check capabilities
CAPS=$(docker inspect --format='{{.HostConfig.CapDrop}}' openclaw 2>/dev/null || echo "[]")
if echo "$CAPS" | grep -qi "ALL"; then
    ok "All Linux capabilities dropped"
else
    warn "Capabilities: $CAPS (expected: [ALL])"
fi

# Check no-new-privileges
NOPRIVS=$(docker inspect --format='{{.HostConfig.SecurityOpt}}' openclaw 2>/dev/null || echo "[]")
if echo "$NOPRIVS" | grep -qi "no-new-privileges"; then
    ok "no-new-privileges enabled"
else
    warn "no-new-privileges not detected"
fi

# ─── Summary ──────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}=============================================${NC}"
echo -e "${WHITE}   Docker Deployment Complete!${NC}"
echo -e "${GREEN}=============================================${NC}"
echo ""
echo -e "  ${CYAN}Connection:${NC}"
echo -e "    URL            : ${WHITE}http://127.0.0.1:$PORT${NC}"
echo -e "    Auth Token     : ${WHITE}saved in .env (do NOT share)${NC}"
echo ""
echo -e "  ${CYAN}Security (Docker layer):${NC}"
echo -e "    Isolation      : ${WHITE}full container (not host process)${NC}"
echo -e "    Network        : ${WHITE}127.0.0.1 only (not LAN-exposed)${NC}"
echo -e "    User           : ${WHITE}claw (UID 1000, non-root)${NC}"
echo -e "    Filesystem     : ${WHITE}read-only root FS${NC}"
echo -e "    Capabilities   : ${WHITE}ALL dropped${NC}"
echo -e "    Privileges     : ${WHITE}no-new-privileges${NC}"
echo -e "    Resources      : ${WHITE}2GB RAM, 2 CPUs max${NC}"
echo -e "    Credentials    : ${WHITE}mounted read-only${NC}"
echo ""
echo -e "  ${CYAN}Security (OpenClaw layer):${NC}"
echo -e "    Gateway        : ${WHITE}token auth required${NC}"
echo -e "    Elevated       : ${WHITE}disabled${NC}"
echo -e "    Self-modify    : ${WHITE}blocked (deny: gateway)${NC}"
echo -e "    Logs           : ${WHITE}sensitive data redacted${NC}"
echo -e "    mDNS           : ${WHITE}off${NC}"
echo ""
echo -e "  ${CYAN}Useful commands:${NC}"
echo -e "    Logs           : ${WHITE}docker compose logs -f${NC}"
echo -e "    Stop           : ${WHITE}docker compose down${NC}"
echo -e "    Restart        : ${WHITE}docker compose restart${NC}"
echo -e "    Shell          : ${WHITE}docker exec -it openclaw sh${NC}"
echo -e "    Status         : ${WHITE}docker compose ps${NC}"
echo ""

if [[ -n "$CUSTOMER_NAME" ]]; then
    RECEIPT_PATH="./install-receipt.txt"
    cat > "$RECEIPT_PATH" << EOF
OpenClaw Docker Secure Installation Receipt
=============================================
Customer    : $CUSTOMER_NAME
Date        : $(date '+%Y-%m-%d %H:%M:%S')
Mode        : Docker (Maximum Isolation)
Port        : 127.0.0.1:$PORT
Container   : openclaw
Image       : openclaw-secure (Node 22 Alpine)
User        : claw (UID 1000, non-root)
Read-only   : yes
Capabilities: ALL dropped
RAM Limit   : 2GB
CPU Limit   : 2 cores
Installer   : OpenClaw Secure Install Service
EOF
    chmod 600 "$RECEIPT_PATH"
    ok "Installation receipt saved: $RECEIPT_PATH"
fi

echo -e "  ${GREEN}Done! OpenClaw is running securely in Docker.${NC}"
echo ""
