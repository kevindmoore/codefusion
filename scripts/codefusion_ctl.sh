#!/usr/bin/env bash
# Starts and stops the CodeFusion Host (the "server") and the desktop app
# while developing from a terminal:
#
#   scripts/codefusion_ctl.sh start          # Host, then the app
#   scripts/codefusion_ctl.sh restart        # stop both, then start Host and app
#   scripts/codefusion_ctl.sh stop           # app and Host
#   scripts/codefusion_ctl.sh server-start   # start only the Host
#   scripts/codefusion_ctl.sh server-stop    # stop only the Host
#   scripts/codefusion_ctl.sh server-restart # restart only the Host (alias: server)
#   scripts/codefusion_ctl.sh app-start      # start only the app
#   scripts/codefusion_ctl.sh app-stop       # stop only the app
#   scripts/codefusion_ctl.sh app-restart    # restart only the app (alias: app)
#   scripts/codefusion_ctl.sh status         # prints: server=up|down app=up|down
#
# The Host runs from source (dart run), so Host changes take effect on
# restart. The app runs with `flutter run -d macos`; its output goes to
# ~/.codefusion/app.log and the Host's to ~/.codefusion/host.log.
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
LOG_DIR="$HOME/.codefusion"
PORT="${CODEFUSION_HOST_PORT:-7420}"
APP_BINARY="$ROOT_DIR/build/macos/Build/Products/Debug/CodeFusion.app/Contents/MacOS/CodeFusion"
APP_PID_FILE="$LOG_DIR/app_flutter_run.pid"
mkdir -p "$LOG_DIR"

if [[ -f "$ROOT_DIR/.env" ]]; then
  set -a
  source "$ROOT_DIR/.env"
  set +a
fi

host_up() { curl -fsS --max-time 2 "http://127.0.0.1:$PORT/health" >/dev/null 2>&1; }
app_up() { pgrep -f "$APP_BINARY" >/dev/null 2>&1; }
app_starting() {
  [[ -f "$APP_PID_FILE" ]] && kill -0 "$(cat "$APP_PID_FILE")" 2>/dev/null
}

stop_host() {
  echo "Stopping the Host..."
  pkill -f "scripts/start_tunnel.sh" 2>/dev/null || true
  pkill -f "$ROOT_DIR/services/host.*bin/codefusion_host.dart" 2>/dev/null || true
  pkill -f "bin/codefusion_host.dart" 2>/dev/null || true
  # The app's built-in Host, or any other Host holding the port.
  pkill -f "CodeFusionHost/bin/codefusion_host" 2>/dev/null || true
  local pids
  pids="$(lsof -ti "tcp:$PORT" -sTCP:LISTEN 2>/dev/null || true)"
  [[ -n "$pids" ]] && echo "$pids" | xargs kill 2>/dev/null || true
  for _ in {1..20}; do host_up || break; sleep 0.25; done
  if host_up; then echo "The Host is still answering on port $PORT."; return 1; fi
  echo "Host stopped."
}

start_host() {
  if host_up; then echo "The Host is already running."; return 0; fi
  local flutter_bin dart_bin
  flutter_bin="$(command -v flutter)" || {
    echo "Flutter was not found on PATH." >&2
    return 1
  }
  dart_bin="$(dirname "$(realpath "$flutter_bin")")/cache/dart-sdk/bin/dart"
  if [[ ! -x "$dart_bin" ]]; then
    echo "The Flutter SDK's Dart executable was not found: $dart_bin" >&2
    return 1
  fi
  # Keep the log bounded: past 5 MB it moves to host.log.1.
  if [[ -f "$LOG_DIR/host.log" ]] && (( $(wc -c < "$LOG_DIR/host.log") >= 5242880 )); then
    mv "$LOG_DIR/host.log" "$LOG_DIR/host.log.1"
  fi
  echo "Starting the Host..."
  (
    cd "$ROOT_DIR/services/host"
    nohup "$dart_bin" run bin/codefusion_host.dart >>"$LOG_DIR/host.log" 2>&1 &
  )
  for _ in {1..60}; do host_up && break; sleep 0.5; done
  if ! host_up; then
    echo "The Host did not start. See $LOG_DIR/host.log"
    return 1
  fi
  if [[ -n "${CODEFUSION_VPS_HOST:-}" ]]; then
    nohup "$ROOT_DIR/scripts/start_tunnel.sh" >>"$LOG_DIR/tunnel.log" 2>&1 &
  fi
  echo "Host is up."
}

stop_app() {
  echo "Stopping the app..."
  if [[ -f "$APP_PID_FILE" ]]; then
    kill "$(cat "$APP_PID_FILE")" 2>/dev/null || true
    rm -f "$APP_PID_FILE"
  fi
  pkill -f "$APP_BINARY" 2>/dev/null || true
  for _ in {1..20}; do app_up || break; sleep 0.25; done
  if app_up; then echo "The app is still running."; return 1; fi
  echo "App stopped."
}

start_app() {
  if app_up; then echo "The app is already running."; return 0; fi
  echo "Starting the app (building first can take a minute)..."
  (
    cd "$ROOT_DIR"
    nohup flutter run -d macos >"$LOG_DIR/app.log" 2>&1 &
    echo $! >"$APP_PID_FILE"
  )
  echo "App is starting. Output: $LOG_DIR/app.log"
}

status() {
  local s="down" a="down"
  host_up && s="up"
  if app_up; then
    a="up"
  elif app_starting; then
    a="starting"
  fi
  echo "server=$s app=$a"
}

case "${1:-}" in
  start) start_host && start_app ;;
  restart) stop_app; stop_host && start_host && start_app ;;
  stop) stop_app; stop_host ;;
  server-start) start_host ;;
  server-stop) stop_host ;;
  server-restart|server) stop_host && start_host ;;
  app-start) start_app ;;
  app-stop) stop_app ;;
  app-restart|app) stop_app && start_app ;;
  status) status ;;
  *)
    echo "usage: $0 start|stop|server-start|server-stop|server-restart|app-start|app-stop|app-restart|status" >&2
    exit 2
    ;;
esac
