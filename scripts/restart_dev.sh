#!/usr/bin/env zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
LOG_DIR="$HOME/.codefusion"
DART="$(dirname "$(realpath "$(command -v flutter)")")/cache/dart-sdk/bin/dart"
mkdir -p "$LOG_DIR"

echo "Stopping existing CodeFusion Desktop and Host..."
# pkill -f is case-sensitive: the built app is CodeFusion.app/.../CodeFusion.
pkill -f "CodeFusion.app/Contents/MacOS/CodeFusion" 2>/dev/null || true
pkill -f "flutter_tools.*-d macos" 2>/dev/null || true
pkill -f "bin/codefusion_host.dart" 2>/dev/null || true

# Ensure port 7420 is free before restarting Host
if lsof -ti :7420 >/dev/null 2>&1; then
  lsof -ti :7420 | xargs kill 2>/dev/null || true
  sleep 1
fi

# Keep the log bounded: past 5 MB it moves to host.log.1 before the Host
# starts writing (the Host does the same when launched another way).
if [[ -f "$LOG_DIR/host.log" ]] && (( $(stat -f%z "$LOG_DIR/host.log") >= 5242880 )); then
  mv "$LOG_DIR/host.log" "$LOG_DIR/host.log.1"
fi

echo "Starting CodeFusion Host..."
(
  cd "$ROOT_DIR/services/host"
  # Append, so errors from before a restart are kept (the Host rotates the
  # file to host.log.1 at 5 MB).
  nohup "$DART" run bin/codefusion_host.dart >>"$LOG_DIR/host.log" 2>&1 &
)

echo "Waiting for Host health check on http://127.0.0.1:7420/health..."
for i in {1..30}; do
  if curl -fsS http://127.0.0.1:7420/health >/dev/null 2>&1; then
    echo "Host is up! (logs: $LOG_DIR/host.log)"
    break
  fi
  sleep 0.5
done

if ! curl -fsS http://127.0.0.1:7420/health >/dev/null 2>&1; then
  echo "Host failed to start. Check $LOG_DIR/host.log"
  exit 1
fi

# Phone access: keep the reverse tunnel to the VPS up alongside the Host.
# Set CODEFUSION_VPS_HOST (e.g. root@2.25.158.88) in the environment or .env.
if [[ -f "$ROOT_DIR/.env" ]]; then
  set -a
  source "$ROOT_DIR/.env"
  set +a
fi
pkill -f "scripts/start_tunnel.sh" 2>/dev/null || true
if [[ -n "${CODEFUSION_VPS_HOST:-}" ]]; then
  echo "Starting reverse tunnel to $CODEFUSION_VPS_HOST (logs: $LOG_DIR/tunnel.log)..."
  nohup "$ROOT_DIR/scripts/start_tunnel.sh" >>"$LOG_DIR/tunnel.log" 2>&1 &
else
  echo "CODEFUSION_VPS_HOST not set; skipping phone tunnel."
fi

echo "Launching CodeFusion Desktop..."
cd "$ROOT_DIR"
exec flutter run -d macos
