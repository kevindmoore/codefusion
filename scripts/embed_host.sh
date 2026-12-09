#!/usr/bin/env zsh
# Builds the CodeFusion Host and embeds it in CodeFusion.app, so the app can
# start it without any script. Run by the "Embed CodeFusion Host" build
# phase of macos/Runner.xcodeproj (so `flutter build macos` and
# `flutter run -d macos` both do it). See docs/PACKAGING.md.
#
#   Contents/Helpers/CodeFusionHost/bin/codefusion_host   the Host
#   Contents/Helpers/CodeFusionHost/lib/*.dylib           native assets (sqlite3)
#   Contents/Library/LaunchAgents/<label>.plist            the login item
#
# The Host is rebuilt only when its sources change (fingerprint of the Host
# and packages/ Dart files, pubspecs and the Dart version); the build is
# cached in build/codefusion_host/. Set CODEFUSION_SKIP_HOST_EMBED=1 to skip.
set -euo pipefail

if [[ "${CODEFUSION_SKIP_HOST_EMBED:-}" == "1" ]]; then
  echo "CODEFUSION_SKIP_HOST_EMBED=1: not embedding the Host."
  exit 0
fi

: "${SRCROOT:?run from the Xcode build phase}"
: "${FLUTTER_ROOT:?FLUTTER_ROOT is not set}"
ROOT_DIR="$(cd "$SRCROOT/.." && pwd)"
HOST_DIR="$ROOT_DIR/services/host"
DART="$FLUTTER_ROOT/bin/dart"
CACHE_DIR="$ROOT_DIR/build/codefusion_host"
CONTENTS="$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH"
DEST="$CONTENTS/Helpers/CodeFusionHost"
AGENT_PLIST="com.mastertechsoftware.codefusion.host.plist"

# Dart and the sqlite3 build hook must not see Xcode's compiler settings
# (SDKROOT, ARCHS, deployment target...), so they run in a clean
# environment.
clean_env=(
  env -i
  "HOME=$HOME"
  "PATH=/usr/bin:/bin:/usr/sbin:/sbin"
  "TMPDIR=${TMPDIR:-/tmp}"
)
[[ -n "${PUB_CACHE:-}" ]] && clean_env+=("PUB_CACHE=$PUB_CACHE")

# Paths are relative to $ROOT_DIR (./services/..., ./packages/...), so the
# test/ and build/ filters only match folders inside the repo, never a
# parent folder of the checkout (e.g. ~/build/codefusion). Build-hook
# inputs (hook/ folders) count too.
fingerprint() {
  {
    "${clean_env[@]}" "$DART" --version 2>&1
    (
      cd "$ROOT_DIR"
      roots=(./services/host/bin ./services/host/lib ./services/host/pubspec.yaml
        ./services/host/pubspec.lock ./packages)
      [[ -d ./services/host/hook ]] && roots+=(./services/host/hook)
      find "${roots[@]}" \
        -type f \( -name '*.dart' -o -name 'pubspec.yaml' \
        -o -name 'pubspec.lock' -o -path '*/hook/*' \) \
        -not -path '*/.dart_tool/*' -not -path '*/test/*' \
        -not -path '*/build/*' -print0 2>/dev/null |
        sort -z | xargs -0 shasum
    )
  } | shasum | cut -d' ' -f1
}

mkdir -p "$CACHE_DIR"
FP="$(fingerprint)"
BUILT="$CACHE_DIR/bundle/bin/codefusion_host"
if [[ -x "$BUILT" && "$(cat "$CACHE_DIR/fingerprint" 2>/dev/null)" == "$FP" ]]; then
  echo "CodeFusion Host unchanged; reusing $CACHE_DIR/bundle"
else
  echo "Building CodeFusion Host (dart build cli)..."
  cd "$HOST_DIR"
  if [[ ! -f .dart_tool/package_config.json ]]; then
    "${clean_env[@]}" "$DART" pub get
  fi
  rm -rf "$CACHE_DIR/bundle" "$CACHE_DIR/fingerprint"
  "${clean_env[@]}" "$DART" build cli -t bin/codefusion_host.dart \
    -o "$CACHE_DIR" --verbosity=warning
  echo "$FP" >"$CACHE_DIR/fingerprint"
fi

rm -rf "$DEST"
mkdir -p "$DEST" "$CONTENTS/Library/LaunchAgents"
ditto "$CACHE_DIR/bundle" "$DEST"
cp "$SRCROOT/Runner/LaunchAgents/$AGENT_PLIST" "$CONTENTS/Library/LaunchAgents/"

# Sign the nested code with the app's identity before Xcode signs the app.
# Hardened runtime (needed for notarization) only with a real identity: an
# ad-hoc signed Host could not load its ad-hoc signed sqlite3 library under
# library validation.
if [[ "${CODE_SIGNING_ALLOWED:-YES}" == "NO" ]]; then
  echo "Code signing not allowed; the Host is left unsigned."
  exit 0
fi
IDENTITY="${EXPANDED_CODE_SIGN_IDENTITY:-}"
[[ -z "$IDENTITY" ]] && IDENTITY="-"
sign_args=(--force --sign "$IDENTITY")
if [[ "$IDENTITY" != "-" ]]; then
  sign_args+=(--options runtime)
  if [[ "${CONFIGURATION:-}" == "Release" ]]; then
    sign_args+=(--timestamp)
  else
    sign_args+=(--timestamp=none)
  fi
fi
for lib in "$DEST"/lib/*.dylib(N); do
  codesign "${sign_args[@]}" "$lib"
done
host_args=()
if [[ "$IDENTITY" != "-" ]]; then
  # Without this the hardened runtime kills the Dart executable at launch.
  host_args+=(--entitlements "$SRCROOT/Runner/HostHelper.entitlements")
fi
codesign "${sign_args[@]}" "${host_args[@]}" \
  --identifier com.mastertechsoftware.codefusion.host \
  "$DEST/bin/codefusion_host"
echo "Embedded CodeFusion Host at $DEST (signed: $IDENTITY)"
