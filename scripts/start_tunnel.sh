#!/usr/bin/env zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
if [[ -f "$ROOT_DIR/.env" ]]; then
  set -a
  source "$ROOT_DIR/.env"
  set +a
fi

VPS_HOST="${1:-${CODEFUSION_VPS_HOST:-}}"
REMOTE_PORT="${CODEFUSION_TUNNEL_REMOTE_PORT:-7420}"
LOCAL_PORT="${CODEFUSION_HOST_PORT:-7420}"

if [[ -z "$VPS_HOST" ]]; then
  echo "Usage: $0 <user@vps-host-or-ip>"
  echo "Or set CODEFUSION_VPS_HOST in your environment or .env file."
  exit 1
fi

# What the options mean:
#   -N                       no remote shell, just forward the port
#   ServerAliveInterval/Max  drop a dead connection after ~90s so we reconnect
#   ExitOnForwardFailure     exit if the VPS port is taken (stale old tunnel)
#   BatchMode                never wait on a password prompt (fails instead)
#   -R remote:local          VPS 127.0.0.1:$REMOTE_PORT -> this Mac's Host
# The VPS side only listens on its own loopback, so a reverse proxy there
# (Caddy/nginx) must serve https://<your domain> and proxy to that port.
FORWARD="${REMOTE_PORT}:127.0.0.1:${LOCAL_PORT}"

# A tunnel left over from an earlier run (its script was killed but its ssh
# kept going) holds the VPS port, and every new attempt then fails with
# "remote port forwarding failed". Close it first.
pkill -f "ssh -N .*-R ${FORWARD}" 2>/dev/null || true

# Stopping this script also stops its ssh, so it can't be orphaned again.
SSH_PID=""
stop_tunnel() {
  [[ -n "$SSH_PID" ]] && kill "$SSH_PID" 2>/dev/null
  exit 0
}
trap stop_tunnel INT TERM HUP

echo "Starting reverse tunnel ($VPS_HOST:$REMOTE_PORT -> 127.0.0.1:$LOCAL_PORT)..."
while true; do
  ssh -N \
    -o BatchMode=yes \
    -o ServerAliveInterval=30 \
    -o ServerAliveCountMax=3 \
    -o ExitOnForwardFailure=yes \
    -R "$FORWARD" \
    "$VPS_HOST" &
  SSH_PID=$!
  wait "$SSH_PID" || true
  SSH_PID=""
  echo "$(date '+%F %T') Tunnel dropped; reconnecting in 5s..."
  sleep 5
done
