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

You need a **Developer ID Application** certificate. One is already in the
owner's keychain: `Developer ID Application: Kevin moore (TELQUP4TY8)`.

1. In Xcode, Runner target → Signing & Capabilities → Release: set the
   signing certificate to *Developer ID Application*. Keep hardened runtime
   on.
2. Build:

   ```
   flutter build macos --release
   ```

3. Check the signatures:

   ```
   codesign --verify --deep --strict build/macos/Build/Products/Release/CodeFusion.app
   ```

4. Zip and notarize. The first time, store an app-specific password with
   `xcrun notarytool store-credentials codefusion-notary`.

   ```
   ditto -c -k --keepParent build/macos/Build/Products/Release/CodeFusion.app CodeFusion.zip
   xcrun notarytool submit CodeFusion.zip --keychain-profile codefusion-notary --wait
   xcrun stapler staple build/macos/Build/Products/Release/CodeFusion.app
   ```

5. Ship the stapled app in a `.dmg` or `.zip`.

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
