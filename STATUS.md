# CodeFusion status

Updated 2026-12-07. The last commit is `405a40c` (2026-12-06 11:49). Everything
below since then is **uncommitted** (about 190 changed files).

## Verified state

Rerun after the last code edit (2026-12-07):

| Check | Result |
|---|---|
| `services/host`: `dart analyze`, `dart test` | clean, 307 passed (2 skipped) |
| App: `flutter analyze`, `flutter test` | clean, 235 passed |
| `packages/providers` | 47 passed |
| `packages/connectivity` | 41 passed |
| `packages/core` | 16 passed |
| `packages/host_client` | 8 passed |
| `flutter build macos --debug` | builds |
| Bundled Host `/health` on a spare port with a temp `HOME` | `{"status":"ok","protocol":"1.0"}` (run by the bugfix agent) |

**Not yet verified:** the file-name copy buttons (below). The table above
predates them; `flutter analyze/test/build` could not run in the sandbox.

## Done since the last commit

### Broken pipe to a dead child no longer escapes (2026-12-10)

- CI (Linux) failed `adapter_process_test` with an uncaught
  `SocketException: Broken pipe`: the ACP adapter wrote to an agent that
  had exited, and nothing listened to `stdin.done`. In the Host that error
  could crash it. Now caught right after each start in the ACP and Claude
  adapters, the codex usage check, terminals and runners; the agent's exit
  is still reported as "exited with code N". New test reproduces it on
  macOS too (fails without the fix).

### Settings → Host: "Quit and stop Host" (2026-12-10)

- Asks first, stops the Host on port 7420 (`HostLauncher.stop()`, sharing
  Restart's stop-and-wait code), then quits the app. A Host that won't
  stop keeps the app open with the reason. 3 launcher + 3 widget tests.

### Mac release packaging (2026-12-10, see `docs/PACKAGING.md`)

- `tool/release_mac.sh`: build → check the Developer ID signature and
  the bundled Host → DMG → sign → notarize → staple → Gatekeeper, plus the
  checksum, a filled-in Homebrew cask and release notes in `build/release/`.
  It never publishes; `--draft` uploads a draft only you can see.
- Release config now signs with Developer ID (manual, hardened runtime,
  `--timestamp`). Debug unchanged.
- Update check: `UpdateChecker` asks GitHub for the latest *published*
  release at launch (Mac release builds) and in Settings → Updates; a
  toolbar button opens the release page. 4 tests.
- `packaging/homebrew/codefusion.rb` cask template; README "Download"
  section.
- Verified: `--skip-notarize` run built, signed (Developer ID, timestamp,
  runtime) and made a 33 MB DMG; Gatekeeper said "Unnotarized Developer
  ID", as expected without notarizing. Notarization itself not run yet:
  needs `xcrun notarytool store-credentials codefusion-notary` first.
- Apple silicon only: the Host can't be cross-built for Intel.

### Launch screen without the icon's tile edges (2026-12-09)
The splash used `app_icon.png`, an opaque rounded tile with light corners,
so its edges showed on the dark launch screen (and Android 12 cut it to a
circle). `tool/make_splash.sh` (ImageMagick) now builds
`assets/splash/splash.png` (the tile's inside faded into `#060B24` along an
oval) and `splash_android12.png` (shrunk to fit Android 12's circle); the
native screens were regenerated with `dart run flutter_native_splash:create`.
Seen as images only, not yet on a phone.

### Phone missed a permission prompt the desktop showed (2026-12-09)
Prompts reached a client only as a live `permission.requested` event. A
phone the OS had suspended, or an app opened after the prompt, reconnects
fresh, and a fresh connect replays nothing, so the prompt sat unseen. Now the
Host lists open prompts (`permission.pending`; `PermissionBroker.show/hide`,
kept from send until answered, stopped or shut down), and the app syncs on
every connect and reconnect (`syncPendingPermissions` in
`workspace_permission_events.dart`). It adds missed prompts with their
notification, drops ones answered elsewhere, and keeps auto-approve rules.
Tests: `test/permission_sync_test.dart`,
`services/host/test/permission_pending_test.dart`. Needs a Host restart and a
new phone build.

### Changed Files: "+" did nothing on a deleted folder (2026-12-09)
Kevin's case: `apps/mobile` was deleted, and git read its `pubspec.lock` as
renamed to `apps/control_panel/pubspec.lock`. The Host's staged list used
rename detection, so the old path, already staged, stayed under Changes.
"+" on the folder then passed it to `git add`, which refused the whole
command, and the app dropped the error. Fixed on the Host: `listStagedPaths`
uses `--no-renames`, and `stageFiles` skips paths with nothing left to stage.
Fixed in the app: a failed stage or unstage now shows a SnackBar. Test:
`services/host/test/git_stage_deleted_test.dart`. Host 343 passed (2
skipped), app 336 passed. Needs a Host restart, which Kevin does himself.

### Model and limits strip in the chat (2026-12-09)
The small "AI limits" chip in the chat header is gone. In its place is a strip
under the header (`ConversationUsagePanel`). Closed, it is one 13px line:
"Claude · Claude Opus 5.5 · context 12% · 5h 33% · week 14%", colored when a
limit nears its end. Tapping it opens it in place, with no dialog: this chat's
context bar, then every provider's limit cards (read from the Host on open,
with a refresh button). On desktop the cards sit side by side. The open state
is remembered (`usagePanelOpen`). Open, the strip is capped at 25% of the
usable height on a phone (35% on desktop), so the chat keeps room with the
keyboard up. It hides while a question is waiting, because the question card
needs that room. The cards moved to `provider_report_card.dart`
(`ProviderReportCard`, `withSessionLimits`). Tests:
`test/conversation_usage_panel_test.dart`, plus the header tests in
`test/usage_chip_test.dart`, which now check the strip. `flutter analyze`
clean, `flutter test` 336 passed. Not yet seen on the simulator. Now unused, for Kevin to delete:
`lib/features/conversation/conversation_usage_chip.dart` (remove its export
from `usage_chip.dart`), `lib/features/conversation/provider_usage_dialog.dart`
and `test/provider_usage_dialog_test.dart`.

### Phone: chat name in the top bar (2026-12-09)
On the Chat tab the top bar shows the open chat's title with its project
underneath (`CompactAppBarTitle`); other tabs keep "CodeFusion". The small
title in the chat panel's header is hidden below 760 px so it isn't shown
twice. Test: `test/compact_app_bar_title_test.dart`. `flutter analyze`
clean, `flutter test` 330 passed. Not yet seen on the simulator.

### Remote access hardening, rest of review Package 4 (2026-12-09)
Verified after the last edit: `flutter analyze` clean, `flutter test` 329
passed; `services/host` clean, 340 passed (2 skipped); `services/relay`
clean, 25 passed; `packages/connectivity` clean, 44 passed;
`packages/host_client` 8 passed. Not tried against a deployed relay.
- **Relay host hijack fixed.** `hostId` is now derived from the Host's
  public key, and the relay challenges each control socket to prove it
  holds the private key before registering or replacing it (`4401`
  otherwise). Shared code: `RelayHostProof` in `packages/connectivity`.
  Existing identities keep their key; the id changes, so a phone paired
  through a relay must scan again (no relay is configured on Kevin's Mac).
- **Relay frame size checked before buffering:** the relay now runs on
  `dart:io` with the same raw-byte frame limiter as the Host's phone
  listener (shelf dropped). Over 2x the limit drops the socket at the frame
  header; between 1x and 2x still closes cleanly with `4413`.
- **Typed address notice:** a remote address entered without scanning
  shows "Protected by TLS only…" (the TLS endpoint, e.g. Cloudflare, can
  read it); scanning gives end-to-end encryption.
- Tests: proof unit tests, relay hijack/timeout/oversize tests, Host
  connector answers a challenge, identity id migration, dialog notice.

### Phone connection UX (2026-12-09)
Verified after the last edit: `flutter analyze` clean, `flutter test` 328
passed; `services/host` `dart analyze` clean, `dart test` 338 passed (2
skipped); `packages/host_client` 8 passed. Not yet tried on a phone.
- **Pairing screen:** a phone still on `127.0.0.1` and not connected shows
  `PairingOnboarding` (steps + Scan QR Code + Enter address) instead of an
  empty chat. Scan/connect logic now lives in `store.pairWith` (the
  connection dialog uses it too). `adb reverse` still works: it connects and
  the screen goes away.
- **Connection banner** (phones): "Connecting…", "Your Mac's tunnel moved.
  Looking up its new address…", or "Can't reach your Mac" + Retry.
  New store signals `isConnecting`, `isRediscovering`, `hostUri`;
  `TunnelRediscovery.attach(onSearching:)` reports the lookup.
- **Network changes:** `NetworkWatcher` (`connectivity_plus`) pings with a
  3 s timeout on Wi-Fi ↔ cellular and reconnects at once if the socket is
  dead. Manual retry resets the backoff.
- **Unpair** in Settings (phones, when paired), with confirmation; clears
  address, Host key, fallbacks and token (`HostEndpointService.clearEndpoint`).
- **Composer:** below 440 px, while a turn runs, Stop/Queue/Send now are
  icon buttons (`ComposerActionButtons`), so the model pickers keep room.
- Tests: `test/mobile_connection_test.dart` (13), clearEndpoint test;
  `error_card_command_test` updated (recoverable tool errors start collapsed).
- **iPhone 17 Pro simulator run (2026-12-09):** `integration_test/mobile_smoke_test.dart`
  (pair by address+token → chat → projects → pull to refresh → More → Files
  → file → back → banner states → Settings → Unpair) passes; Maestro 2.13
  (`tool/sim_smoke/allow_notifications.yaml`) taps the iOS "Allow
  notifications" alert. Run: `flutter test integration_test/mobile_smoke_test.dart
  -d <sim> --dart-define=CF_HOST_TOKEN=$(cat ~/.codefusion/host_token)`;
  `tool/sim_smoke/shoot.sh <log> <sim>` screenshots each `STEP:` line.
  Fixed from it: File Explorer crash when leaving with a file open; second
  back arrow in the app bar; banner hidden by the pairing screen on
  127.0.0.1 with a token; notification prompt now asked after the first
  connect, not over the pairing screen. Banner states were set directly
  (not a real drop); QR scan, Android back and a running-turn composer were
  not exercised on the simulator.
- Known: a failed *first* connect on a paired phone does not auto-retry
  (Retry, foreground or a network change does). `workspace_store.dart` was
  already over 500 lines before this round.

### Copy button beside file names in replies (2026-12-07, round 2)
- **Root cause of round 1 missing it:** the blue file names in replies are
  inline `` `code` `` spans drawn by `FormattedMessageText._parseInline`
  in `scheme.primary` (indigo/blue). Round 1 only changed the grey
  `path:line` chips under the reply (`MessageBubble._fileRefRegex`, few
  extensions, needs `:line`), so the blue names never got an icon.
- Other renderers checked: Markdown links `[x](y)` are not parsed (plain
  text, not blue); Read groups, tool rows and the changed-files card show
  file names in grey, not blue.
- Fix: new `file_reference.dart` (`FileReference.tryParse`) decides which
  inline code spans are files (any `dir/name.ext`, dotfiles, or a bare
  name with a known extension; not commands, URLs, `widget.text`). Each
  gets a small always-visible copy icon right after it (`WidgetSpan`, reuses
  `CopyIconButton` with a new `dense` size). It copies the full path without
  `:line[:col]` and shows a check mark plus "Copied" for 1.5 s.
- Navigation unchanged: inline code spans never opened files and still
  don't; the `path:line` chips still open the editor (`FileLinkChip`, from
  round 1, also has a copy icon).
- Tests: `test/file_link_chip_test.dart` (chip copy, chip open, inline
  copy of full path, 320 px layout), `test/file_reference_test.dart`.

**Actual verification (2026-12-07, sandboxed run):**

| Command | Exit | Result |
|---|---|---|
| `dart format` (SDK dart, 7 changed files) | 0 | formatted |
| Parser cases via SDK `dart run` scratch script (13 cases) | 0 | 13/13 pass |
| `flutter test test/file_link_chip_test.dart test/file_reference_test.dart` | 1 | did not start |
| `flutter analyze` | 1 | did not start |
| `flutter test` | 1 | did not start |
| `flutter build macos --debug` | 1 | did not start |
| Relaunch app, visual check | — | not done |

All four `flutter` commands stop in `bin/internal/update_engine_version.sh`:
writing `/Users/kevin/flutter/bin/cache/engine.stamp.tmp.*` and
`engine.realm` is denied. SDK `dart analyze` also fails: it cannot read
`/Users/kevin/.pub-cache` (packages) or write `~/.dart-tool` (telemetry).
Visual check not possible: `open` is blocked and Kevin restarts the app
himself. Needed: write to `/Users/kevin/flutter/bin/cache`, read
`/Users/kevin/.pub-cache`, then rerun the commands above.

### Bundled Host (see `docs/PACKAGING.md`)
- The Host is built with `dart build cli` and embedded in `CodeFusion.app`
  (`Contents/Helpers/CodeFusionHost/`) by `scripts/embed_host.sh`, which
  runs as an Xcode build phase. It is rebuilt only when its sources change.
- The app starts the Host when it opens, unless one already answers on 7420.
  The Host gets the login-shell `PATH` (`zsh -i -l -c`, so `.zshrc` counts).
- Settings → Host: *Keep running after quit* (default on), *Start at
  login* (SMAppService, macOS 13+, default off), *Restart Host*.
- The app bar shows "CodeFusion Host isn't running" with a Start button.
- App sandbox is off (both entitlements files). With a real signing
  identity the Host runs under the hardened runtime with
  `allow-unsigned-executable-memory` (`macos/Runner/HostHelper.entitlements`);
  without it macOS kills the Host at launch (exit 137).
- `scripts/restart_dev.sh` still works; the app uses that Host if it is up.

### Auto model router
- Gemma E2B was tested and rejected (at most 75%). Results:
  `research/router_spike/RESULTS.md`.
- Router now uses Claude Haiku through the `claude` CLI (subscription, no
  API key): 78% on the 32-case set, 1 under-route, about 3 s per call. Kevin
  has selected it in Settings → Router model. A local backend remains an option.
- Requests over 4 KB are truncated; a signed-out CLI turns Auto off with a
  "sign in" message until Test succeeds or 10 minutes pass.

### Permissions
- Risky commands (rm, rmdir, mv, chmod, chown, sudo, kill, killall, pkill,
  dd, shred, truncate) can only be remembered as the exact command.
- Parser holes closed: `${…}` hiding comments or heredocs, `[`/`test`
  subscripts, symlinks in file rules, `git diff --output` and similar.
  Regression tests in `services/host/test/permission_bypass_test.dart`.
- Permission card redesigned: "Remember next time" section, deny buttons on
  the left, allow on the right, works at phone width.

### Review fixes (`docs/REVIEW_FINDINGS_2026-12-06.md`)
- Turns can no longer get stuck: cancel is checked before and after
  routing, cancel clears pending permissions, failures always end the turn,
  repeated sends are deduped.
- Child processes no longer inherit API keys
  (Anthropic/OpenAI/Gemini/OpenRouter/Bedrock/Vertex). This is intentional
  (subscription only) and means Bedrock/Vertex/proxy setups won't work.
- Client: heartbeat every 20 s (dead after 2 misses), connect timeout,
  offline messages queued per chat, only 20 recent chats kept in memory.
- Attachments deleted with their chat; old or oversized ones pruned
  (30 days / 500 MB). Remote WebSocket frames size-limited.
- `host.log` rotates to `host.log.1` at 5 MB.
- Large files split so each is under 500 lines.

### Review of the router and bundling (8 bugs, all fixed with tests)
Restart waiting for the old Host to free the port, Auto while signed out,
`.zshrc` PATH, stale pid signalling, huge prompts, read timeouts, build
fingerprint paths, older clients resetting the router backend.

### Earlier in this round
Attachment upload, tunnel rediscovery through an encrypted ntfy post, phone
pairing UI, scanner zoom.

## Open decisions for Kevin
1. A rule naming a symlink (e.g. `Read(keys/**)`) also covers the link's
   target. Recommendation: keep it.
2. A broad `Bash(git *)` rule allows `git -c core.pager=…`. Narrower git
   rules already block it. Fix is optional.
3. Bare `X=$(…);` assignments: keep the current blocklist (recommended) or
   switch to a strict allowlist.
4. Messages typed offline in a chat whose last turn failed still send on
   reconnect. Keep or hold them?

## Still to do
- Test on a real phone: attachments, tunnel rediscovery on cellular, scanner
  zoom, the new permission card, notifications, File Explorer back, pull to
  refresh, pairing screen on a fresh install, connection banner, Wi-Fi ↔
  cellular switch, Unpair, composer while a turn runs.
- Switch to the bundled Host: stop the dev Host once, reopen the app.
- Notarized release: Developer ID certificate is present; needs
  `notarytool` credentials (steps in `docs/PACKAGING.md`).
- Commit the work once it has been tried.
- `services/host/lib/src/setup/tool_locator.dart` still reads the PATH with
  `-lc` (no `.zshrc`). Same result on Kevin's Mac today; low priority.

## Deferred
- Relay: per-IP rate/connection limits and backpressure (in
  `docs/REMOTE_ACCESS.md` known gaps; no content exposure).
