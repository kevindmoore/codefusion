#!/usr/bin/env zsh
# Renders the README screenshots (docs/images/*.png) from the real app with
# demo data, so no real projects or conversations appear. Rerun after UI
# changes.
set -euo pipefail
ROOT="${0:A:h:h}"
cd "$ROOT"
FLUTTER_ROOT="${FLUTTER_ROOT:-$(cd "$(dirname "$(readlink -f "$(command -v flutter)")")/.." && pwd)}"
export FLUTTER_ROOT
mkdir -p docs/images
flutter test --update-goldens tool/screenshots/readme_screenshots_test.dart
ls -la docs/images
