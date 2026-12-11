# Packaging the desktop app

macOS first; Windows is [below](#windows).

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
launch (macOS and Windows release builds) and when Settings opens. Drafts and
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

## Windows

A per-user installer, `CodeFusion-<version>-Setup.exe`, made with
[Inno Setup](https://jrsoftware.org/isinfo.php). It needs no administrator
prompt and installs to `%LOCALAPPDATA%\Programs\CodeFusion` (where VS Code
and other developer tools go), with a Start menu entry and an uninstaller.
A newer installer updates the app in place. `%USERPROFILE%\.codefusion`
(projects, conversations, pairing) is never touched, by updates or by
uninstalling.

MSIX was not used: its container limits starting arbitrary command-line
tools, which is what CodeFusion does all day.

### What is installed

| Path in the install folder | What it is |
|---|---|
| `codefusion.exe`, `*.dll`, `data\` | The Flutter app (`flutter build windows`) |
| `CodeFusionHost\bin\codefusion_host.exe` | The Host, built with `dart build cli` |
| `CodeFusionHost\lib\sqlite3.dll` | Its native sqlite3 library |

`HostLauncher` looks for the Host there, next to `codefusion.exe`, and
starts it like on macOS (see above). Windows has no login shell, so the
Host gets the app's own `PATH`, and it writes `host.log` itself. With
*Keep CodeFusion Host running after you quit* off, the app stops the Host
when its window closes (in Dart; macOS does it natively).

Unlike macOS, the Host is **not** added by `flutter build windows` or
`flutter run -d windows`: dev runs use the Host from
`scripts/restart_dev.ps1`, and only the release script bundles one.

The installer (`packaging/windows/codefusion.iss`) stops the bundled Host
before replacing or removing its files. It matches the Host by its full
path in the install folder, so a development Host (`dart run`) keeps
running. Its `AppId` must never change: Windows uses it to recognize an
update.

There is no "Start Host when you log in" item on Windows yet; Settings
shows that row only on macOS.

### Signing

Unsigned installers work, but SmartScreen warns about them ("Windows
protected your PC") until enough people have run them. Two setups are
supported; the script uses whichever is configured, in the environment or
in the checkout's `.env`.

#### Option A: Azure Artifact Signing (recommended)

Microsoft's signing service, formerly *Trusted Signing*; pages and role
names use both names. About $10/month (Basic). Microsoft holds the key and
the certificate, so there is no hardware token, and Microsoft-issued
signatures build SmartScreen reputation quickly. **Individual developers
qualify only in the United States and Canada**; elsewhere, use option B.

One-time setup (a few minutes of clicking, then waiting days for identity
validation):

1. **Azure subscription.** Sign in at portal.azure.com with a
   pay-as-you-go subscription. The billing account's name and address must
   match your government ID exactly, because the validation form uses them.
2. **Register the provider.** Subscription → Resource providers →
   `Microsoft.CodeSigning` → Register (or
   `az provider register --namespace Microsoft.CodeSigning`).
3. **Create the signing account.** Search the portal for *Artifact
   Signing* (or *Trusted Signing*) → Create: a resource group, a name
   (e.g. `codefusion`), a region near you, and the Basic tier. The region
   decides the **endpoint** URL, shown on the account's overview page (for
   example `https://eus.codesigning.azure.net` for East US).
4. **Give yourself the roles.** On the account: Access control (IAM) →
   Add role assignment, for your own user:
   - *Artifact (Trusted) Signing Identity Verifier*, to request validation
   - *Artifact (Trusted) Signing Certificate Profile Signer*, the only role
     that can sign
5. **Validate your identity.** Account → Identity validation → New →
   **Public** → **Individual**. You confirm with a government ID and a
   selfie through Microsoft's verification partner. Wait until the status
   is **Completed** (often a few days).
6. **Create a certificate profile.** Account → Certificate profiles →
   Create → **Public Trust**, choosing the completed validation. Note the
   profile's name.
7. **Install the tools on this PC:**
   ```
   winget install -e --id Microsoft.Azure.ArtifactSigningClientTools
   winget install -e --id Microsoft.AzureCLI
   ```
   The client tools contain the signing plugin
   (`Azure.CodeSigning.Dlib.dll`) and a recent `signtool.exe`; the script
   finds both. Then sign in once with `az login`. The plugin uses that
   login, which lasts a while; when it expires, signing fails with an
   authentication error, and `az login` again fixes it.
8. **Write `metadata.json`**, outside the checkout, for example
   `%USERPROFILE%\.codefusion-signing\metadata.json`:
   ```json
   {
     "Endpoint": "https://eus.codesigning.azure.net",
     "CodeSigningAccountName": "codefusion",
     "CertificateProfileName": "codefusion-public"
   }
   ```
9. **Point the script at it**, in the checkout's `.env` (not committed):
   ```
   CODEFUSION_SIGN_METADATA=C:\Users\<you>\.codefusion-signing\metadata.json
   ```
   Only if the script can't find the plugin, also set
   `CODEFUSION_SIGN_DLIB` to the full path of `Azure.CodeSigning.Dlib.dll`.

A `403 Forbidden` while signing almost always means one of these: the
Signer role is missing (or was added minutes ago), a name or the endpoint
in `metadata.json` is wrong, or the validation or profile isn't active yet.

#### Option B: a certificate you buy

An OV code-signing certificate from a CA (Sectigo, DigiCert, SSL.com…),
roughly $200–400 a year. Since 2023 the key must live on a hardware token
or in the CA's cloud HSM, so the CA ships a USB token or sets up their
signing service. EV certificates no longer skip SmartScreen's reputation
check, so OV is enough.

Plug in the token so Windows lists the certificate (`certmgr.msc` →
Personal → Certificates), copy its thumbprint (double-click → Details →
Thumbprint), and set in `.env`:

```
CODEFUSION_SIGN_THUMBPRINT=<thumbprint without spaces>
```

The token's software may ask for its PIN for each file signed (three per
release).

With either set up, the script signs `codefusion.exe`,
`codefusion_host.exe` and the installer, with a timestamp, and checks
that Windows trusts the installer's signature. With neither, it builds an
unsigned installer and says so. Signing is done on a copy
(`build\windows_release\`), so Flutter's own output in `build\windows\` is
never signed and can't carry an old signature into a later build.

Tested on 2026-12-11 with a temporary self-signed certificate: all three
files were signed and timestamped, and the trust check rejected the
self-signed root, as it should. The Azure route is untested until an
account exists: its setup checks (missing plugin, missing or invalid
`metadata.json`) were tried, the signing call itself was not.

### Making a release

1. Once: `winget install JRSoftware.InnoSetup`, the signing setup above,
   and `winget install GitHub.cli` then `gh auth login` if you use
   `-Draft`.
2. Use the same `version:` in `pubspec.yaml` as the Mac release (the tag
   is `v<version>`).
3. Run `tool\release_windows.ps1` (from PowerShell:
   `powershell -ExecutionPolicy Bypass -File tool\release_windows.ps1`). It
   builds the app and the Host, starts the bundled Host on a spare port
   with a throwaway data folder to check that it answers `/health`, signs,
   and makes the installer. Output, in `build\release\`:
   - `CodeFusion-<version>-Setup.exe` and its `.sha256`
   - `notes-windows.md`, the Windows part of the release notes
4. `-Draft` uploads it. If `tool/release_mac.sh --draft` already made the
   draft for this version, the installer is added to it; otherwise a new
   draft is made. Paste the Windows notes into the draft and press
   **Publish** when both downloads are there.

`-Unsigned` skips signing even when it is set up, for a quick local
installer. The script also works from a 32-bit (x86) PowerShell.

To try an installer without touching your installed copy:

```
CodeFusion-<version>-Setup.exe /VERYSILENT /NOICONS /DIR=%TEMP%\cf-test
%TEMP%\cf-test\unins000.exe /VERYSILENT
```

### x64 only

`dart build cli` builds the Host for the CPU it runs on, so the script
refuses to run on a Windows on ARM PC. The x64 build runs on ARM PCs
through Windows' x64 emulation. A native ARM64 build would need an ARM64
PC to build the Host and `flutter build windows` for ARM64.

### winget (optional)

Once releases are signed, the installer can be submitted to
[winget-pkgs](https://github.com/microsoft/winget-pkgs) (for example with
`wingetcreate new <installer URL>`), like the Homebrew cask on macOS. Inno
Setup installers accept the `/VERYSILENT` switch winget uses.
