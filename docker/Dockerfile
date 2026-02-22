# ═══════════════════════════════════════════════════════════════════════
#  OpenClaw Secure Docker Image
#  Maximum isolation: non-root, read-only FS, no capabilities
#  By: OpenClaw Secure Install Service
# ═══════════════════════════════════════════════════════════════════════

# ── Stage 1: Build ────────────────────────────────────────────────────
FROM node:22-alpine AS builder

# Install OpenClaw globally (with ignore-scripts to avoid native build issues)
RUN npm install -g --ignore-scripts openclaw@latest \
    && npm cache clean --force

# ── Stage 2: Runtime ──────────────────────────────────────────────────
FROM node:22-alpine AS runtime

LABEL maintainer="OpenClaw Secure Install Service"
LABEL description="OpenClaw AI agent — hardened Docker image"
LABEL security.isolation="maximum"

# Install minimal runtime dependencies
RUN apk add --no-cache \
        git \
        curl \
        python3 \
        tini \
    && rm -rf /var/cache/apk/*

# Create non-root user 'claw' with fixed UID/GID
RUN addgroup -g 1000 claw \
    && adduser -u 1000 -G claw -s /bin/sh -D claw

# Copy OpenClaw from builder stage
COPY --from=builder /usr/local/lib/node_modules /usr/local/lib/node_modules
COPY --from=builder /usr/local/bin/openclaw /usr/local/bin/openclaw

# Create directory structure with correct ownership
RUN mkdir -p /home/claw/.openclaw/credentials \
             /home/claw/.openclaw/workspace \
             /home/claw/workspace \
    && chown -R claw:claw /home/claw

# Copy entrypoint script
COPY --chown=claw:claw entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

# ── Security hardening ────────────────────────────────────────────────

# Switch to non-root user
USER claw
WORKDIR /home/claw

# Expose gateway port (will be bound to 127.0.0.1 by docker-compose)
EXPOSE 3000

# Health check — verify agent is responsive
HEALTHCHECK --interval=30s --timeout=10s --start-period=15s --retries=3 \
    CMD openclaw doctor 2>/dev/null || exit 1

# Use tini as PID 1 for proper signal handling
ENTRYPOINT ["/sbin/tini", "--"]
CMD ["/usr/local/bin/entrypoint.sh"]
