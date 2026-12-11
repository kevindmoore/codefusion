# Plan: CodeFusion on Windows

Goal: the desktop app and its Host run natively on Windows 10/11 (x64 first,
ARM64 later), drive the same AI tools, and pair with the same phone app. The
phone app, the relay and the encrypted connection need no changes.

This plan comes from a survey of the code (December 2026). Counts are
approximate.

## Where we start

Most of the code is plain Dart and already portable. The Mac assumptions are
concentrated in a few places:

| Area | What assumes macOS/Unix | Where |
| --- | --- | --- |
| Home folder | `HOME` env var (Windows has `USERPROFILE`) | 15 files: Host, providers, app |
| Terminal | `script -q /dev/null` to get a pseudo-terminal; `/bin/zsh` / `/bin/bash` | `services/host/lib/src/terminals/terminal_manager.dart` |
| Process signals | `SIGHUP`, `SIGUSR1/2` (Dart throws on Windows; only `sigterm`/`sigkill` work) | `terminal_manager.dart`, `process_engine.dart` (Flutter hot reload) |
| Finding tools | Login-shell `PATH` (`zsh -ilc`), Homebrew paths, `which` | `lib/services/login_shell_path.dart`, `services/host/lib/src/setup/tool_locator.dart` |
| Starting CLIs | `Process.start('claude', …)` finds `claude.exe` but not `claude.cmd`, which is how npm installs tools on Windows | providers adapters, Host |
| Starting/stopping the Host | `/usr/sbin/lsof`, `/bin/ps`, `/bin/sh` | `lib/services/host_launcher.dart` |
| Paths | `.split('/')` on paths | ~19 files |
| Opening things | `/usr/bin/open` | `update_checker.dart`, external editor |
| Shortcuts and menus | `meta:` shortcuts (Cmd); the macOS menu bar (`PlatformMenuBar`) | 13 shortcuts, 2 files |
| Packaging | `.app`, DMG, notarization, Homebrew cask | `tool/release_mac.sh` |

Already done: file permission changes (`chmod`) are skipped on Windows in 9
places, and the file editor keeps `\r\n` line endings.

Plugins: `file_selector`, `shared_preferences`, `flutter_secure_storage`
(Credential Manager), `connectivity_plus`, `package_info_plus`, `xterm` and
`flutter_local_notifications` all support Windows. `mobile_scanner` doesn't,
but only phones use it.

## Phase 0: a way to build and test on Windows

1. **CI first.** Add a `windows-latest` job to `.github/workflows/ci.yml` that
   runs the `core`, `providers`, `connectivity` and Host test suites. Mark it
   `continue-on-error` at first; its failures are the to-do list.
2. **A Windows machine.** Windows 11 ARM in Parallels on the Mac covers
   everyday work; a real x64 PC (or a cloud VM) checks the x64 build before
   each release.
3. Generate the runner: `flutter create --platforms=windows .`

Done when: CI shows a Windows run and we have a list of failing tests.

## Phase 1: the Host runs on Windows (no UI)

The Host is where most of the work is, and it can be tested from the
command line.

1. **One place for platform facts.** Add `PlatformPaths` in `core`: home
   folder, the CodeFusion data folder (`%USERPROFILE%\.codefusion`), the
   user's `.claude` folder, and the default shell. Replace the 15 `HOME`
   lookups with it.
2. **Paths.** Replace `.split('/')` and string joins on file paths with
   `package:path`. Keep `/` for paths that come from git, which always uses
   forward slashes.
3. **Starting tools.** One `resolveExecutable(name)` helper: search `PATH`
   with `PATHEXT` (`.exe`, `.cmd`, `.bat`) and start `.cmd` files through
   `cmd /c`. Use it in every provider adapter and in `tool_locator`.
4. **Stopping processes.** Use only `sigterm`/`sigkill` on Windows. Kill
   whole process trees with `taskkill /T /F /PID`, because Windows doesn't
   end child processes when the parent ends.
5. **Tool discovery.** Skip the login-shell `PATH` step on Windows, because
   the process already inherits the user's `PATH`. Add the common install
   folders (npm global, `%LOCALAPPDATA%\Programs`).
6. **Git.** Requires Git for Windows. Check `core.autocrlf` handling in the
   diff and staging code.

Done when: the Host test suite passes on the Windows CI job, and a phone can
pair with a Host running on Windows and run a Claude Code turn.

## Phase 2: the desktop app on Windows

1. **Starting and stopping the Host.** Replace `lsof`/`ps` in
   `host_launcher.dart`: the Host writes its process ID to
   `~/.codefusion/host.pid`, and the app checks that process and the port.
   Use the same approach on macOS, which removes the `lsof` dependency there
   too.
2. **Shortcuts.** Use `control:` instead of `meta:` on Windows (one helper so
   each shortcut is defined once) and show "Ctrl" in shortcut hints.
3. **Menus.** The macOS menu bar doesn't exist on Windows. Every menu action
   must also be reachable from the app bar, the command palette or
   Settings. Check them one by one.
4. **Opening things.** Use `explorer` / `start` for links and folders, and
   find the external editors' Windows paths (VS Code `code.cmd`, IntelliJ
   `idea64.exe`).
5. **Window chrome and fonts.** Check the custom app bar on Windows title
   bars, and fall back from `monospace` to Cascadia Mono / Consolas.

Done when: the app installs, starts its Host, and the main flows (projects,
conversation, permissions, changed files, diff, commit, pairing) work on
Windows.

## Phase 3: the AI tools on Windows

Check each tool's own Windows support and how CodeFusion starts it:

| Tool | Windows status to confirm |
| --- | --- |
| Claude Code | Native Windows build. Runs shell commands through Git Bash, so the `Bash(...)` permission rules keep working. |
| Codex | Native support is newer than WSL support. Test permissions and sandboxing. |
| Antigravity, OpenCode | Check native support and the install method. |
| LM Studio / Ollama | Local HTTP; should just work. |

Also check `claude_settings_composer.dart`, which writes into the user's
`.claude` folder.

## Phase 4: terminal and app runners

1. **Terminal.** `script` doesn't exist on Windows. Use ConPTY (the Windows
   pseudo-console) through a package such as `flutter_pty` (Windows support
   to verify) or a small `dart:ffi` binding. The default shell is
   PowerShell, falling back to `cmd.exe`.
2. **Flutter hot reload.** `SIGUSR1/2` don't exist. Send `r` / `R` to
   `flutter run`'s input instead, which works on every platform. Switch all
   platforms to it so there's one code path.
3. **Runner presets.** `npm`, `pnpm`, `yarn` and `gradlew` are `.cmd`/`.bat`
   on Windows; use the helper from phase 1.

## Phase 5: packaging and release

**Done (2026-12-11), except signing credentials and winget:** Inno Setup,
per-user; `tool/release_windows.ps1`; see the Windows section of
`docs/PACKAGING.md`.

1. **Installer.** MSIX (clean installs and updates; can go in the Microsoft
   Store later) or Inno Setup (a plain `.exe` installer). MSIX's sandbox may
   limit starting arbitrary CLIs, so try it early; Inno Setup is the safe
   choice.
2. **Signing.** Unsigned installers get SmartScreen warnings. Azure Trusted
   Signing costs about $10/month and is the cheapest option.
3. **`tool/release_windows.ps1`**, like `release_mac.sh`: build the app,
   build the Host (`dart build cli` on Windows), bundle, sign, and write the
   release notes. Publishing stays a manual step.
4. **Updates.** The update check chooses the release asset for the current
   platform. Optional: a `winget` manifest, like the Homebrew cask.

## Phase 6: docs

README "Download" and "Setting up" sections for Windows (Git for Windows,
Node, how to install each AI tool), and a Windows section in
`docs/PACKAGING.md`.

## Order and size

Phases 0–1 come first and give the most value: they make the Host portable,
which phases 2–5 depend on. A rough guess is a few focused weeks for 0–2,
then 3–5 depending on how each AI tool behaves on Windows.

## Fallback

If native Windows support for an AI tool is poor, the Host can run inside
WSL while the app runs on Windows. That's worse for users (two
environments, file paths in both) and is only worth it if phase 3 finds a
blocker.
