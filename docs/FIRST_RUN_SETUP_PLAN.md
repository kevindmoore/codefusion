# First-Run Setup — Plan

Added 2026-12-04 at Kevin's request.

Status (2026-12-04): **detection done.** `setup.status` / `setup.complete`
(`HostSetupHandler`, `SetupChecker`, `ToolLocator`); the setup screen opens on
first connect and from Settings → Setup. Tools are found through the Host's
PATH, the login shell's PATH and common install folders. Not yet: one-click
installs, sign-in checks, opening install pages in the browser (the button
copies the link), and passing the found paths to the provider adapters.

## Goal

When someone installs CodeFusion and opens it for the first time, a setup
screen finds the coding tools CodeFusion drives, says which are missing or not
signed in, and offers to install or sign in to each one. After setup, at least
one provider can run a turn. The same screen stays available later
(Settings → Setup) to add a provider or fix one that broke.

## What it checks

One row per provider, each with three states: **installed** (and which
version), **signed in**, and **ready** (a short test call works).

| Provider | Detect | Sign in | Notes |
|----------|--------|---------|-------|
| Claude Code | `claude --version` | Claude's own login (subscription) | Required for the default routing table |
| Codex | `codex --version` | Codex's own login (ChatGPT plan) | |
| Antigravity | `agy --version` | Google sign-in | |
| OpenCode | `opencode --version` | none for local models | Runs local models with tools (see MODEL_ROUTER_PLAN Phase 4) |
| Local model server | `GET <url>/v1/models` | none | LM Studio, Ollama or any OpenAI-compatible server; also picks the router model |

Plus the tools a project needs: `git` (required for review) and, for Flutter
projects, the `flutter` SDK. These are **detected only**: the row says what's
missing and links to the official install page. Installing them is up to the
user (Kevin, 2026-12-04).

**AI providers get a one-click install** (Kevin, 2026-12-04): each missing
provider row has an Install button that runs the vendor's official install for
the user, so they don't have to find and paste commands. It is an option, never
automatic; the row also shows the manual steps for anyone who prefers them.

The exact install and sign-in commands for each tool are **checked against
each vendor's current official instructions when this is built** and kept in
one data table, not scattered through code. Vendors change them often.

## How it works

- **The Host does the checks and installs**, not the app. The desktop app is
  sandboxed and can't run installers; the Host already runs provider
  processes. New Host methods: `setup.status` (all rows) and
  `setup.install` / `setup.signIn` (one provider), with progress streamed as
  events into the setup screen's log.
- **Detect, never assume.** Look on `PATH` and in each tool's documented
  install locations, and record the path found. This replaces the
  machine-specific guesses in `ModelDiscoveryService` and the adapters
  (`~/.local/bin/agy`, `~/.lmstudio/bin/lms`) noted in MODEL_ROUTER_PLAN.
- **Nothing installs without a click.** Each Install button shows the exact
  command it will run and where it comes from before it runs. Only official
  sources (the vendor's installer or package). No `sudo`. If a step needs a
  terminal or a browser (most sign-ins do), CodeFusion opens it and then
  re-checks, instead of trying to type into it.
- **Prerequisites are explained, not installed silently.** If an installer
  needs Node.js or Homebrew and it's missing, the row says so with a link.
- **Local model server:** CodeFusion doesn't install LM Studio or Ollama (they
  are desktop apps). It finds a running server, lists its models, suggests a
  small one as the router model and a large one for local coding, and says
  when they won't both fit in memory.
- **Re-check on demand and on Host start.** A provider that disappears or signs
  out shows on the setup screen and in the provider dropdown, instead of
  failing mid-turn.

## First run

1. The app connects to the Host (existing Connect flow).
2. The Host has no "setup done" flag, so the app opens the setup screen.
3. The screen runs `setup.status` and shows each row. The user installs or
   signs in to what they want; "Skip" is always allowed.
4. "Finish" saves the flag. The provider dropdown and the routing table only
   offer providers that are ready.

## Done when

- A fresh macOS user account with none of the tools sees every row as
  missing, can install and sign in to Claude Code from the screen, and can
  then run a turn.
- Each provider's check is covered by tests with a fake command runner
  (installed, missing, signed out, broken install).
- No install command runs without the user's click, and every command run is
  written to `host.log`.

## Open questions for Kevin

1. Which providers are required for "setup done": at least one, or Claude
   Code specifically? Recommendation: at least one.

Decided 2026-12-04: Flutter (and git) are detected and linked, not installed;
AI providers are detected and can be installed with one click.
