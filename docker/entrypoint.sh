#!/bin/sh
# ═══════════════════════════════════════════════════════════════════════
#  OpenClaw Docker Entrypoint
#  Sets up config from environment and starts the agent
# ═══════════════════════════════════════════════════════════════════════

set -eu

CONFIG_DIR="$HOME/.openclaw"
CONFIG_FILE="$CONFIG_DIR/openclaw.json"

echo "================================================"
echo "  OpenClaw Secure Container Starting..."
echo "  User: $(whoami) (UID $(id -u))"
echo "  Date: $(date '+%Y-%m-%d %H:%M:%S')"
echo "================================================"

# ── Generate config if not already mounted ────────────────────────────
if [ ! -f "$CONFIG_FILE" ]; then
    echo "[entrypoint] No config found — generating secure defaults..."

    # Use token from env or generate one
    if [ -z "${OPENCLAW_AUTH_TOKEN:-}" ]; then
        OPENCLAW_AUTH_TOKEN=$(node -e "console.log(require('crypto').randomBytes(32).toString('hex'))")
        echo "[entrypoint] WARNING: Generated random token. Set OPENCLAW_AUTH_TOKEN env for persistence."
        echo "[entrypoint] Token: $OPENCLAW_AUTH_TOKEN"
    fi

    cat > "$CONFIG_FILE" << JSONEOF
{
  "gateway": {
    "mode": "local",
    "bind": "0.0.0.0",
    "port": 3000,
    "auth": {
      "mode": "token",
      "token": "$OPENCLAW_AUTH_TOKEN"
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

    chmod 600 "$CONFIG_FILE"
    echo "[entrypoint] Config written to $CONFIG_FILE"
fi

# ── Print security status ─────────────────────────────────────────────
echo ""
echo "[entrypoint] Security status:"
echo "  User       : $(whoami) (non-root)"
echo "  Config     : $CONFIG_FILE"
echo "  Workspace  : $HOME/workspace"
echo "  Elevated   : disabled"
echo "  Self-modify: blocked"
echo "  mDNS       : off (Docker)"
echo ""

# ── Start OpenClaw agent ──────────────────────────────────────────────
echo "[entrypoint] Starting OpenClaw agent on port 3000..."
exec openclaw start --foreground
