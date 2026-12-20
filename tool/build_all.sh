#!/usr/bin/env zsh
# Builds the CodeFusion store/release files for macOS, Android and iOS.
# Nothing is uploaded or published: everything lands in build/release/.
#
#   tool/build_all.sh                    all three
#   tool/build_all.sh android ios        only the platforms named
#   tool/build_all.sh --skip-notarize    Mac DMG without notarizing (local
#                                        check; other Macs refuse it)
#   tool/build_all.sh --build-number 7   override the +N in pubspec.yaml
#                                        (the stores refuse a number twice)
#
# Each platform runs even if an earlier one failed; the summary at the end
# says which worked. Exit code is non-zero if any failed.
#
# The Windows installer (CodeFusion-<version>-Setup.exe) can't be built on a
# Mac: run tool/release_windows.ps1 on the Windows PC.
#
# Needs, once:
#   mac      see tool/release_mac.sh (Developer ID cert, notary profile)
#   android  android/key.properties and the keystore it names
#   ios      Xcode signed in to team TELQUP4TY8 (automatic signing)
set -uo pipefail

ROOT="${0:A:h:h}"
cd "$ROOT"

PLATFORMS=()
MAC_ARGS=()
BUILD_NUMBER=""
while (( $# )); do
  case "$1" in
    mac|macos) PLATFORMS+=(mac) ;;
    android) PLATFORMS+=(android) ;;
    ios) PLATFORMS+=(ios) ;;
    --skip-notarize) MAC_ARGS+=(--skip-notarize) ;;
    --build-number)
      shift
      [[ "${1:-}" == <-> ]] || { print -u2 -- "--build-number needs a whole number"; exit 64; }
      BUILD_NUMBER="$1" ;;
    -h|--help) sed -n '2,21p' "$0"; exit 0 ;;
    *) print -u2 "Unknown option: $1 (try --help)"; exit 64 ;;
  esac
  shift
done
(( ${#PLATFORMS} )) || PLATFORMS=(mac android ios)

step() { print -P "\n%B==> $1%b"; }

VERSION_LINE="$(sed -n 's/^version: *//p' pubspec.yaml)"
VERSION="${VERSION_LINE%%+*}"
PUB_BUILD="${VERSION_LINE#*+}"
[[ "$PUB_BUILD" == "$VERSION_LINE" ]] && PUB_BUILD=""
BUILD="${BUILD_NUMBER:-$PUB_BUILD}"
NUMBER_ARGS=()
[[ -n "$BUILD_NUMBER" ]] && NUMBER_ARGS=(--build-number "$BUILD_NUMBER")
OUT="$ROOT/build/release"
LOG_DIR="$ROOT/build/release-logs"
mkdir -p "$LOG_DIR"

step "CodeFusion $VERSION (build ${BUILD:-?}) for: ${PLATFORMS[*]}"
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Note: the working tree has uncommitted changes; they go into these builds."
fi

typeset -A RESULT
typeset -A ARTIFACT

# Runs one platform's build with its output also saved to a log.
run() {
  local name="$1"; shift
  local log="$LOG_DIR/$name.log"
  step "Building $name (log: ${log#$ROOT/})"
  if "$@" 2>&1 | tee "$log"; then
    RESULT[$name]=ok
  else
    RESULT[$name]=FAILED
  fi
}

build_mac() {
  [[ "$(uname)" == Darwin ]] || { echo "macOS builds need a Mac"; return 1; }
  tool/release_mac.sh "${MAC_ARGS[@]}"
}

build_android() {
  [[ -f android/key.properties ]] ||
    { echo "android/key.properties is missing, so the bundle can't be signed"; return 1; }
  flutter build appbundle --release "${NUMBER_ARGS[@]}" &&
    flutter build apk --release "${NUMBER_ARGS[@]}" &&
    mkdir -p "$OUT" &&
    cp build/app/outputs/bundle/release/app-release.aab \
      "$OUT/CodeFusion-$VERSION-$BUILD.aab" &&
    cp build/app/outputs/flutter-apk/app-release.apk \
      "$OUT/CodeFusion-$VERSION-$BUILD.apk"
}

build_ios() {
  [[ "$(uname)" == Darwin ]] || { echo "iOS builds need a Mac"; return 1; }
  flutter build ipa --release "${NUMBER_ARGS[@]}" || return 1
  local ipa=(build/ios/ipa/*.ipa(N))
  (( ${#ipa} )) || { echo "flutter build ipa made no .ipa"; return 1; }
  mkdir -p "$OUT" && cp "${ipa[1]}" "$OUT/CodeFusion-$VERSION-$BUILD.ipa"
}

for p in mac android ios; do
  (( ${PLATFORMS[(Ie)$p]} )) || continue
  run "$p" "build_$p"
done

[[ "${RESULT[mac]:-}" == ok ]] && ARTIFACT[mac]="$OUT/CodeFusion-$VERSION.dmg"
[[ "${RESULT[android]:-}" == ok ]] &&
  ARTIFACT[android]="$OUT/CodeFusion-$VERSION-$BUILD.aab (Play), .apk (sideload)"
[[ "${RESULT[ios]:-}" == ok ]] && ARTIFACT[ios]="$OUT/CodeFusion-$VERSION-$BUILD.ipa"

step "Summary"
FAILED=0
for p in mac android ios; do
  (( ${PLATFORMS[(Ie)$p]} )) || continue
  if [[ "${RESULT[$p]}" == ok ]]; then
    printf '  %-8s ok      %s\n' "$p" "${ARTIFACT[$p]}"
  else
    printf '  %-8s FAILED  see %s\n' "$p" "${LOG_DIR#$ROOT/}/$p.log"
    FAILED=1
  fi
done
if [[ "${RESULT[ios]:-}" == ok ]]; then
  echo "\nUpload the .ipa with Transporter or: xcrun altool --upload-app -t ios -f <ipa> ..."
fi
if [[ "${RESULT[android]:-}" == ok ]]; then
  echo "Upload the .aab in Play Console (Release > Create new release)."
fi
exit $FAILED
