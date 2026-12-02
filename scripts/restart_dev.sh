#!/usr/bin/env zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
LOG_DIR="$HOME/.codefusion"
mkdir -p "$LOG_DIR"

echo "Stopping existing CodeFusion Desktop and Host..."
pkill -f "codefusion.app/Contents/MacOS/codefusion" 2>/dev/null || true
pkill -f "flutter_tools.*-d macos" 2>/dev/null || true
pkill -f "bin/codefusion_host.dart" 2>/dev/null || true

# Ensure port 7420 is free before restarting Host
if lsof -ti :7420 >/dev/null 2>&1; then
  lsof -ti :7420 | xargs kill 2>/dev/null || true
  sleep 1
fi

echo "Starting CodeFusion Host..."
(
  cd "$ROOT_DIR/services/host"
  nohup dart run bin/codefusion_host.dart >"$LOG_DIR/host.log" 2>&1 &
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

echo "Launching CodeFusion Desktop..."
cd "$ROOT_DIR"
exec flutter run -d macos
