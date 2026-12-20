#!/usr/bin/env zsh
# Builds a signed, notarized CodeFusion.dmg for a GitHub release.
# Nothing is published: by default the files only land in build/release/.
# See docs/PACKAGING.md.
#
#   tool/release_mac.sh                  build, sign, notarize, staple
#   tool/release_mac.sh --skip-notarize  quick local check (Gatekeeper will
#                                        refuse this DMG on other Macs)
#   tool/release_mac.sh --draft          also upload it as a *draft*
#                                        GitHub release, which only you can
#                                        see until you press Publish
#
# Needs, once:
#   - the "Developer ID Application" certificate in your keychain
#   - xcrun notarytool store-credentials codefusion-notary
#   - gh auth login (only for --draft)
set -euo pipefail

ROOT="${0:A:h:h}"
cd "$ROOT"

NOTARIZE=1
DRAFT=0
for arg in "$@"; do
  case "$arg" in
    --skip-notarize) NOTARIZE=0 ;;
    --draft) DRAFT=1 ;;
    -h|--help) sed -n '2,16p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 64 ;;
  esac
done

step() { print -P "\n%B==> $1%b"; }
fail() { print -u2 "Error: $1"; exit 1; }

VERSION="$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' pubspec.yaml)"
[[ -n "$VERSION" ]] || fail "no version in pubspec.yaml"
TAG="v$VERSION"
OUT="$ROOT/build/release"
APP="$ROOT/build/macos/Build/Products/Release/CodeFusion.app"
DMG="$OUT/CodeFusion-$VERSION.dmg"
NOTARY_PROFILE="codefusion-notary"

step "Checking what this release needs (version $VERSION)"
[[ "$(uname -m)" == "arm64" ]] ||
  fail "build on an Apple silicon Mac: the bundled Host is built for this Mac's CPU only"
IDENTITY="$(security find-identity -v -p codesigning |
  sed -n 's/.*"\(Developer ID Application: .*\)"/\1/p' | head -1)"
[[ -n "$IDENTITY" ]] || fail "no Developer ID Application certificate in the keychain"
echo "Signing as: $IDENTITY"
if (( NOTARIZE )); then
  xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1 ||
    fail "no notary credentials; run: xcrun notarytool store-credentials $NOTARY_PROFILE"
fi
if (( DRAFT )); then
  gh auth status >/dev/null 2>&1 || fail "gh is not signed in; run: gh auth login"
  gh release view "$TAG" >/dev/null 2>&1 &&
    fail "a release $TAG already exists; bump the version in pubspec.yaml"
fi
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Note: the working tree has uncommitted changes; they go into this build."
fi

step "Building the app"
flutter build macos --release

step "Checking signatures"
codesign --verify --deep --strict --verbose=2 "$APP"
# Captured first: with pipefail, `grep -q` closing the pipe early would
# count as a failure.
SIGN_INFO="$(codesign -dv --verbose=2 "$APP" 2>&1)"
[[ "$SIGN_INFO" == *"Authority=Developer ID Application"* ]] ||
  fail "the app is not signed with Developer ID (check the Release signing in Xcode)"
# Notarization refuses the debugger entitlement Xcode can inject.
ENTITLEMENTS="$(codesign -d --entitlements - --xml "$APP" 2>/dev/null || true)"
[[ "$ENTITLEMENTS" != *"get-task-allow"* ]] ||
  fail "the app has the get-task-allow entitlement; Release needs CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO"
HOST_BIN="$APP/Contents/Helpers/CodeFusionHost/bin/codefusion_host"
[[ -x "$HOST_BIN" ]] || fail "the bundled Host is missing from the app"
codesign --verify --strict "$HOST_BIN"
echo "Host CPU: $(lipo -archs "$HOST_BIN")"

step "Making the DMG"
# Only this script's own files: build/release also holds the Android, iOS
# and Windows builds.
mkdir -p "$OUT"
rm -rf "$OUT/dmg" "$DMG" "$DMG.sha256" "$OUT/codefusion.rb" "$OUT/notes.md"
mkdir -p "$OUT/dmg"
ditto "$APP" "$OUT/dmg/CodeFusion.app"
ln -s /Applications "$OUT/dmg/Applications"
# `hdiutil create` is deprecated; `diskutil image` makes the same
# compressed (UDZO) image, as APFS (fine: the app needs macOS 12).
diskutil image create from --format UDZO --volumeName "CodeFusion $VERSION" \
  "$OUT/dmg" "$DMG" >/dev/null
rm -rf "$OUT/dmg"
codesign --force --timestamp --sign "$IDENTITY" "$DMG"

if (( NOTARIZE )); then
  step "Notarizing (usually a few minutes)"
  # notarytool exits 0 even when Apple rejects the file, so read the status.
  RESULT="$(xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" \
    --wait --output-format json)"
  echo "$RESULT"
  SUB_ID="$(sed -n 's/.*"id" *: *"\([^"]*\)".*/\1/p' <<< "$RESULT" | head -1)"
  STATUS="$(sed -n 's/.*"status" *: *"\([^"]*\)".*/\1/p' <<< "$RESULT" | head -1)"
  if [[ "$STATUS" != "Accepted" ]]; then
    echo "\nApple's notarization log:"
    xcrun notarytool log "$SUB_ID" --keychain-profile "$NOTARY_PROFILE" || true
    fail "notarization status: ${STATUS:-unknown} (submission $SUB_ID)"
  fi
  xcrun stapler staple "$DMG"
  step "Asking Gatekeeper"
  spctl --assess --type open --context context:primary-signature --verbose=2 "$DMG"
else
  echo "\nNot notarized (--skip-notarize): other Macs will refuse this DMG."
fi

step "Writing the checksum, Homebrew cask and release notes"
SHA="$(shasum -a 256 "$DMG" | awk '{print $1}')"
echo "$SHA  ${DMG:t}" > "$DMG.sha256"
sed -e "s/__VERSION__/$VERSION/" -e "s/__SHA256__/$SHA/" \
  packaging/homebrew/codefusion.rb > "$OUT/codefusion.rb"
cat > "$OUT/notes.md" <<EOF
## CodeFusion $VERSION

Download **CodeFusion-$VERSION.dmg**, open it and drag CodeFusion to
Applications.

Needs a Mac with Apple silicon (M1 or later) and macOS 12 or later, plus
git and at least one AI coding tool (Claude Code, Codex or Antigravity).
Settings → Setup checks them for you.

SHA-256: \`$SHA\`

### Changes

- (write what changed)
EOF

if (( DRAFT )); then
  step "Uploading a draft release (not published)"
  gh release create "$TAG" "$DMG" "$DMG.sha256" \
    --draft --target "$(git rev-parse HEAD)" \
    --title "CodeFusion $VERSION" --notes-file "$OUT/notes.md"
  echo "Draft $TAG is ready. Edit the notes and press Publish on GitHub:"
  gh release view "$TAG" --json url --jq .url
fi

step "Done"
echo "DMG:          $DMG"
echo "Checksum:     $DMG.sha256"
echo "Cask:         $OUT/codefusion.rb"
echo "Notes:        $OUT/notes.md"
if (( ! DRAFT )); then
  echo "\nTo upload it as a draft yourself:"
  echo "  gh release create $TAG '$DMG' '$DMG.sha256' --draft --title 'CodeFusion $VERSION' --notes-file '$OUT/notes.md'"
fi
