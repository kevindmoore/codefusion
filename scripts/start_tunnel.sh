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

echo "Starting reverse tunnel ($VPS_HOST:$REMOTE_PORT -> 127.0.0.1:$LOCAL_PORT)..."
exec ssh -N \
  -o ServerAliveInterval=30 \
  -o ServerAliveCountMax=3 \
  -o ExitOnForwardFailure=yes \
  -R "${REMOTE_PORT}:127.0.0.1:${LOCAL_PORT}" \
  "$VPS_HOST"
