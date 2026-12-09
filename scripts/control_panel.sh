#!/usr/bin/env zsh
# Opens the CodeFusion Control Panel (apps/control_panel).
#
#   scripts/control_panel.sh           # open it, building first if needed
#   scripts/control_panel.sh --build   # rebuild, then open
#
# It only opens the panel window. It never starts or stops the Host or the
# app; that is what the panel's buttons do.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PANEL_DIR="$ROOT_DIR/apps/control_panel"
APP="$PANEL_DIR/build/macos/Build/Products/Release/CodeFusion Control.app"

stale() {
  # True when any source file is newer than the built app.
  [[ -n "$(find "$PANEL_DIR/lib" "$PANEL_DIR/macos/Runner" "$PANEL_DIR/pubspec.yaml" \
    -type f -newer "$APP/Contents/MacOS/CodeFusion Control" 2>/dev/null | head -1)" ]]
}

if [[ "${1:-}" == "--build" ]] || [[ ! -d "$APP" ]] || stale; then
  echo "Building the Control Panel..."
  (cd "$PANEL_DIR" && flutter build macos) || {
    echo "Build failed." >&2
    exit 1
  }
fi

if pgrep -f "CodeFusion Control.app/Contents/MacOS" >/dev/null 2>&1; then
  echo "The Control Panel is already open; bringing it forward."
fi
open "$APP"
