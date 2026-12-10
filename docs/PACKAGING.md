# Packaging the macOS app

CodeFusion.app carries its own Host, so nobody has to run a script to
start it.

## What is in the app

| Path inside `CodeFusion.app` | What it is |
|---|---|
| `Contents/Helpers/CodeFusionHost/bin/codefusion_host` | The Host, built with `dart build cli` |
| `Contents/Helpers/CodeFusionHost/lib/libsqlite3.dylib` | Its native sqlite3 library |
| `Contents/Library/LaunchAgents/com.mastertechsoftware.codefusion.host.plist` | The "Start Host when you log in" item |

The **Embed CodeFusion Host** build phase in `macos/Runner.xcodeproj` runs
`scripts/embed_host.sh` on every `flutter build macos` and
`flutter run -d macos`. The script rebuilds the Host only when its Dart
sources, pubspecs or the Dart version change; the build is cached in
`build/codefusion_host/`. Set `CODEFUSION_SKIP_HOST_EMBED=1` to skip it.

## How the Host starts

- **When the app opens** (`lib/services/host_launcher.dart`): if something
  already answers `http://127.0.0.1:7420/health`, the app uses it. Otherwise
  it starts the bundled Host detached, with the user's login-shell `PATH`
  (apps opened from Finder get only `/usr/bin:/bin:/usr/sbin:/sbin`, which
  would hide `claude`, `git`, `flutter` and `cloudflared`), and logs to
  `~/.codefusion/host.log`.
- **Settings → Host**:
  - *Keep CodeFusion Host running after you quit* (default on). The phone
    can still connect while the desktop app is closed.
  - *Start Host when you log in* (default off). It uses `SMAppService`
    (macOS 13 and later), and the item runs the Host with `--login-path` so
    it resolves the login-shell `PATH` itself.
  - *Restart Host*.
  - *Quit and stop Host*: asks first, stops whichever Host owns port 7420,
    then quits the app (the app is no use without a Host). If the Host
    won't stop, the app stays open and says why.
- **When the Host is unreachable**, the app bar shows "CodeFusion Host isn't
  running" with a Start button.
- Only one Host can own port 7420. A second one exits with code 2.

## Signing

The app is **not sandboxed** (`com.apple.security.app-sandbox` is `false`).
CodeFusion runs other command-line tools, so it cannot ship on the Mac App
Store. It is distributed as a signed, notarized download instead.

`embed_host.sh` signs the Host and its dylib with the app's identity before
Xcode signs the app. With a real identity it uses the hardened runtime and
`macos/Runner/HostHelper.entitlements`, which grants
`com.apple.security.cs.allow-unsigned-executable-memory`. **Without that
key, macOS kills the Dart executable at launch (exit 137).** This was
measured on 2026-12-06: `allow-jit` alone is not enough.

## Release build and notarization

Releases are built on the owner's Mac by `tool/release_mac.sh`, not in
CI: CI would need the signing certificate and notary key as secrets, and
GitHub's Mac runners are often unavailable. **Nothing is ever published by
the script**; the owner presses Publish on GitHub.

The Release configuration signs with **Developer ID Application** (manual
signing, hardened runtime, secure timestamp). Debug still uses Apple
Development. Release also sets `CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO`:
otherwise Xcode adds `com.apple.security.get-task-allow` and Apple rejects
the notarization (seen on 2026-12-10, submission `563b3a68…`).

### One-time setup

- The *Developer ID Application* certificate in the keychain (already
  there: `Developer ID Application: Kevin moore (TELQUP4TY8)`).
- Notary credentials: create an app-specific password at
  appleid.apple.com, then
  `xcrun notarytool store-credentials codefusion-notary`.
- `gh auth login`, only if you use `--draft`.

### Making a release

1. Bump `version:` in `pubspec.yaml` (the tag becomes `v<version>`) and
   commit.
2. Run `tool/release_mac.sh`. It checks the prerequisites, builds, checks
   that the app is Developer ID–signed and the Host is inside and signed,
   makes `CodeFusion-<version>.dmg` (app plus an Applications shortcut),
   signs it, notarizes and staples it, and asks Gatekeeper. Output, in
   `build/release/`:
   - `CodeFusion-<version>.dmg` and its `.sha256`
   - `codefusion.rb`, the Homebrew cask with the version and checksum
   - `notes.md`, release notes to edit
3. Upload it as a **draft**: rerun with `--draft`, or run the
   `gh release create … --draft` command the script prints. A draft is
   visible only to you.
4. On GitHub, edit the notes and press **Publish**. Only then does it become
   the "latest release" that the app's update check and the download link
   see.

`--skip-notarize` makes a quick local DMG to check the build; Gatekeeper
rejects it on other Macs ("Unnotarized Developer ID").

### Apple silicon only

Flutter builds the app for both CPUs, but `dart build cli` builds the Host
for the CPU it runs on, and Dart cannot cross-compile it for macOS. The
script refuses to run on an Intel Mac, and the cask declares
`depends_on arch: :arm64`. An Intel build would need its own Intel Mac and
a `lipo`-merged Host.

### Update check

`lib/services/update_checker.dart` asks
`api.github.com/repos/kevindmoore/codefusion/releases/latest` once at
launch (Mac release builds only) and when Settings opens. Drafts and
pre-releases never count. A newer version shows a download button in the
toolbar and in **Settings → Updates**; both open the release page. It does
not download or install anything (Sparkle could do that later; its Flutter
plugin is unmaintained since 2024 and needs CocoaPods, so it was left out).

### Homebrew (optional)

`packaging/homebrew/codefusion.rb` is the cask template. To offer
`brew install --cask kevindmoore/codefusion/codefusion`, create a public
repo `kevindmoore/homebrew-codefusion` and copy `build/release/codefusion.rb`
to `Casks/codefusion.rb` there after each published release.

## Development

`scripts/restart_dev.sh` still starts the Host from source with
`dart run`. The app sees that Host on 7420 and does not start the bundled
one. To switch to the bundled Host, stop the dev Host once (quit it, or run
`pkill -f codefusion_host`) and reopen the app.

To try the bundled Host without touching your real data:

```
HOME=/tmp/cfprobe CODEFUSION_HOST_PORT=7499 \
  build/macos/Build/Products/Debug/CodeFusion.app/Contents/Helpers/CodeFusionHost/bin/codefusion_host
curl http://127.0.0.1:7499/health
```
