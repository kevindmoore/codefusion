# CodeFusion

One workspace for AI coding agents. CodeFusion drives the command-line coding
tools you already use (Claude Code, Codex, Antigravity, Grok, OpenCode, or a local
model) from a single desktop app, with a built-in diff viewer, Git review,
terminal and app runner. Your phone can follow along and give instructions
from anywhere.

It is written entirely in Dart and Flutter.

![The CodeFusion workspace: projects, a conversation with Claude, and the files it changed](docs/images/workspace.png)

## What you can do with it

- **Talk to several AI coding tools in one place.** Each project has its own
  conversations, and you pick the tool and model per conversation, or let
  **Auto** choose a model for each request.
- **Review what the AI changed.** Changed Files lists the files, the Diff
  Viewer shows each change side by side, and "Review Changes" on a reply shows
  only the files that turn touched. Stage, comment and commit from the same
  panel; **AI Message** has Claude write the commit message for you to edit.

  ![The Diff Viewer showing one of the files a turn changed](docs/images/diff.png)

- **Stay in control.** Permission prompts let you allow once, or always allow
  or deny a kind of command. Nothing runs without a rule or your say-so.
- **Run your app.** Start, stop and restart it from the App Runner panel and
  watch its logs. There are ready-made runners for Flutter (with hot
  reload), Node.js scripts (npm, pnpm, yarn, bun), web dev servers, Docker
  Compose, Python, Go, Rust (Cargo) and Java/Kotlin (Gradle or Maven), plus
  a Custom runner for any other command. The Terminal sits under the conversation, and
  any command in a reply has a Run button that types it there for you.
- **Open files where you like.** Pick any editor, such as IntelliJ IDEA,
  VS Code or any application on your Mac, in Settings. Every changed file has
  an "Open in ..." button.
- **Keep working while away.** A phone pairs with the Mac by QR code and
  reaches it over an end-to-end encrypted connection.

Closing the app does not stop a running agent. The **Host** (below) owns the
AI processes, so work continues and your phone can still connect.

## How it is built

| Part | What it does |
| --- | --- |
| `lib/` | The desktop app (macOS) and the phone layout: Flutter, Material 3, [signals](https://pub.dev/packages/signals) for state, a docking workspace. |
| `services/host` | **The Host**: a background Dart program that owns the AI tool processes, Git and worktrees, app runners, terminals, permissions, saved state (SQLite via Drift), and the WebSocket the apps talk to. |
| `services/relay` | An optional small server that passes encrypted messages between a phone and the Host. See its [README](services/relay/README.md). |
| `packages/core` | Shared data models and the Host protocol. |
| `packages/persistence` | The SQLite database. |
| `packages/providers` | Adapters for each AI tool (Claude Code, Codex, Antigravity, Grok, OpenCode, OpenAI-compatible local servers such as LM Studio). |
| `packages/intelligence` | Context building, and optional [LifeOS](https://github.com/danielmiessler/LifeOS) support when installed. |
| `packages/connectivity` | Pairing codes and the Noise end-to-end encryption. |
| `packages/host_client` | The shared client the apps use to talk to the Host. |

More detail is in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md). The
engineering rules for contributors are in [`AGENTS.md`](AGENTS.md).

## Download

The desktop apps are on the
[Releases page](https://github.com/kevindmoore/codefusion/releases); the
phone apps are in the App Store and Google Play:

- **Mac:** open **CodeFusion-x.y.z.dmg** and drag CodeFusion to
  Applications. It is signed and notarized, so it opens without warnings.
  Needs a Mac with **Apple silicon** (M1 or later) and **macOS 12** or
  later.
- **Windows:** run **CodeFusion-x.y.z-Setup.exe**. It installs for your
  user only (no administrator prompt) and adds CodeFusion to the Start
  menu. Needs 64-bit **Windows 10** (1809) or **11**, and
  [Git for Windows](https://git-scm.com/download/win).
- **iPhone and iPad:** [CodeFusion AI Harness on the App Store](https://apps.apple.com/us/app/codefusion-ai-harness/id6845757406).
- **Android:** [CodeFusion on Google Play](https://play.google.com/store/apps/details?id=com.mastertechsoftware.codefusion).
- The phone apps control the Mac (or Windows PC) app; they don't run AI
  tools themselves. Without a computer to pair with, **Try the demo** on the
  pairing screen shows a sample project.
- You still need **git** and at least one AI tool (see below). On first
  launch the setup screen shows what it found.
- The app tells you when a newer version is published: a green download
  button in the toolbar, and **Settings → Updates**. It opens the release
  page; it never installs anything by itself.

To build it yourself instead, read on.

## Setting up

### You need

- **macOS** with **Xcode** (the desktop app is a macOS app today).
- **Flutter 3.50.1 or newer** (Dart 3.14 or newer). Check with
  `flutter --version`.
- **Git**.
- **At least one AI tool**, installed and signed in:
  - [Claude Code](https://docs.claude.com/en/docs/claude-code) (`claude`)
  - Codex (`codex`)
  - Antigravity (`agy`)
  - Grok (`grok`)
  - OpenCode (`opencode`)
  - or a local model server such as LM Studio or Ollama

  CodeFusion's setup screen (below) checks which of these it can find.
- Optional: the `flutter` SDK for projects you run from the App Runner, and
  `cloudflared` for reaching your Mac from a phone away from home.

### Run it

```sh
git clone <this repository>
cd codefusion
flutter pub get
flutter run -d macos
```

That is all. The first build also builds the Host and puts it inside the app
(the "Embed CodeFusion Host" build step), and the app starts it for you.
There is no separate server to launch.

On first launch a **setup screen** lists each AI tool and what it found
(installed, which version, where). It is detect-only for now: if a tool is
missing, install it yourself and reopen the screen from **Settings → Setup**.

### Add a project and start

1. **File → Add Project** (⌘O) and choose a project folder. It must be a real
   project folder; your home folder or `/` are refused.
2. **File → New Conversation** (⌘N), pick a tool and model (or Auto), and
   type a request.
3. Send with **⌘↩**. While a task is running, **⇧⌘↩** queues the message to
   send when it finishes.

### Find your way around

The icon bar on the left names every view: Projects, Chat, Changes, Diff,
Files, Git, Run, Logs, Terminal, Memory and Diagnose. The gear at the bottom
(or **⌘,**) opens Settings in its own window.

| Shortcut | Action |
| --- | --- |
| ⌘↩ | Send message |
| ⇧⌘↩ | Queue message until the task finishes |
| ⌘N / ⌘O | New conversation / Add project |
| ⌘R | Review changes |
| ⌘K | Command palette |
| ⌘, | Settings |
| ⌃\` | Show the Terminal |
| ⌘/ | All keyboard shortcuts |

### Choose your editor

**Settings → External Editor.** Pick IntelliJ IDEA or VS Code (these open a
file at the right line), or **Choose Application...** to use anything else on
your Mac. The choice is saved per project.

## Using it from your phone

1. On the Mac, open **Settings → Connect phone** to show a QR code. Switch on
   **Same Wi-Fi** (phone and Mac on one network) and/or **Free Cloudflare
   tunnel** (works from anywhere; needs `cloudflared` installed).
2. On the phone, install the app from the
   [App Store](https://apps.apple.com/us/app/codefusion-ai-harness/id6845757406)
   or [Google Play](https://play.google.com/store/apps/details?id=com.mastertechsoftware.codefusion)
   (or build it with `flutter run` on a connected device), tap **Pair with
   Mac** in Settings, then scan the code.

You can also run your own relay or an SSH tunnel to a server of yours. All of
it is end-to-end encrypted, and the tunnel and relay never see your content. The details, and the trade-offs of each route, are in
[`docs/REMOTE_ACCESS.md`](docs/REMOTE_ACCESS.md) and
[`docs/SECURITY_AND_CONNECTIVITY.md`](docs/SECURITY_AND_CONNECTIVITY.md).

## The Host

The Host listens on `ws://127.0.0.1:7420` and nothing else can reach it
without an access token. Its data lives in `~/.codefusion/` (database, log
`host.log`, access token, encryption key).

- **Settings → Host** can keep it running after you quit the app, start it
  when you log in, and restart it. If it is not running, the app bar says so
  and offers a Start button.
- Only one Host can own port 7420.
- To run it by hand while developing:

  ```sh
  cd services/host
  /path/to/flutter/bin/dart pub get
  /path/to/flutter/bin/dart run bin/codefusion_host.dart
  ```

  or use `scripts/restart_dev.sh`, which restarts the Host and relaunches the
  app.
- **Control Panel** (`apps/control_panel`): a small desktop app with separate
  **Server (Host)** and **Desktop App** cards (each with **Start**, **Restart**,
  and **Stop** buttons plus a live status badge) and **Start All** / **Stop All**
  actions. On macOS/Linux, **Hot Restart** loads Dart changes into an app
  started from the panel without rebuilding it; plugin, native and version
  changes still need **Restart**. It runs in pure Dart (no `zsh` or shell script
  required). Build it once with `cd apps/control_panel && flutter build macos` and open
  `build/macos/Build/Products/Release/CodeFusion Control.app` (drag it to the
  Dock to keep it handy). Host output goes to `~/.codefusion/host.log`. For
  terminal use on macOS/Linux, `scripts/codefusion_ctl.sh` provides the same
  subcommands via `bash`.

| Setting | Meaning |
| --- | --- |
| `CODEFUSION_HOST_PORT` | Port to listen on (default 7420). |
| `CODEFUSION_HOST_TOKEN` | Use this access token instead of a generated one (at least 16 characters). |
| `CODEFUSION_HOST_LOG` | Log file path (default `~/.codefusion/host.log`). |
| `CODEFUSION_SKIP_HOST_EMBED=1` | Skip building the Host into the app at build time. |
| `CODEFUSION_VPS_HOST` | `user@server` for the optional SSH tunnel to your own server (in `.env`, which is not committed). |

Packaging, signing and notarizing a release build are covered in
[`docs/PACKAGING.md`](docs/PACKAGING.md).

## Developing

Run these before sending a change; CI runs the same:

```sh
flutter analyze && flutter test                      # the app
for p in packages/* services/host; do                # each Dart package
  (cd $p && dart pub get && dart analyze && dart test)
done
```

Some packages have no tests; `dart test` will say so. Generated files
(`*.g.dart`, `*.freezed.dart`) are committed; after changing a model,
regenerate with `dart run build_runner build --delete-conflicting-outputs`
in that package.

Other documents in [`docs/`](docs/): the model router
([`MODEL_ROUTER_PLAN.md`](docs/MODEL_ROUTER_PLAN.md)), first-run setup
([`FIRST_RUN_SETUP_PLAN.md`](docs/FIRST_RUN_SETUP_PLAN.md)), Git and
worktrees ([`GIT_AND_WORKSPACE.md`](docs/GIT_AND_WORKSPACE.md)).

## Troubleshooting

- **"CodeFusion Host isn't running".** Click Start in the app bar, or check
  `~/.codefusion/host.log`. Another program may hold port 7420.
- **A tool is "not found" in setup.** The Host looks on your login shell's
  `PATH` and common install folders. Make sure the tool works in a normal
  Terminal window, then reopen **Settings → Setup**.
- **Changes to the Host do not show up.** The app starts a Host that is
  already running rather than a new one. Use **Settings → Host → Restart
  Host**, or `scripts/restart_dev.sh`.

## Credits

CodeFusion adapts ideas and some code from several open-source projects. See
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) for each project, its
license and what was used.

## License

Apache License 2.0. See [`LICENSE`](LICENSE).
