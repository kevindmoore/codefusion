# CodeFusion Architecture & Host Protocol

## 1. Three-Component System
1. **CodeFusion Host (`services/host`)**: Persistent Dart daemon owning project registry, conversations, AI provider processes, generic process runners, Git/worktree operations, shared memory/context, permissions, notifications, and remote WebSocket/HTTP endpoints.
2. **CodeFusion Desktop (`apps/desktop`)**: Flutter Material 3 desktop workspace (macOS Apple Silicon primary; Windows/Linux compatible) with configurable docking, graphical diff review, source viewer, and runner controls.
3. **CodeFusion Mobile (`apps/mobile`)**: Lightweight Flutter remote client (Android primary; iOS compatible) sharing the exact same Host protocol contracts without requiring local Git, SDKs, or AI CLIs.

## 2. Proposed Dart Pub Workspace Structure
```text
codefusion/
  pubspec.yaml              # Dart pub workspace root
  apps/
    desktop/                # Flutter desktop app
    mobile/                 # Flutter mobile remote app
  services/
    host/                   # Persistent Dart Host daemon
  packages/
    core/                   # Shared models, Freezed contracts, protocol envelopes
    host_client/            # WebSocket/HTTP client + reconnect/sequence sync
    persistence/            # Drift SQLite schema & migrations
    providers/              # Unified AI provider interface + Claude/Codex/ACP/OpenCode adapters
    intelligence/           # Optional intelligence wrapper + built-in context/memory + LifeOS adapter
    git_service/            # Git CLI driver, non-invasive checkpoints, worktree manager, diff parser
    process_runner/         # Generic Dart process engine + declarative module schema
    connectivity/           # Noise_NK E2EE channel, pairing offers, device revocation
    desktop_workspace/      # Docking layout engine, panel registry, diff & source widgets
  modules/
    flutter/                # Flutter SDK module (devices --machine, run, hot reload/restart)
    web_runner/             # Basic web dev runner module
  prototypes/               # Phase 0 verified PoCs (host_runner_poc, desktop_ui_poc)
  docs/                     # Architecture & research docs
```
Create packages only as ownership boundaries require them during implementation.

## 3. Host Communication Protocol
Validated in [host_protocol.dart](file:///Users/kevin/Projects/FlutterApps/codefusion/prototypes/host_runner_poc/lib/host_protocol.dart):
- **Transport**: `shelf` + `shelf_web_socket` (or `dart:io` `HttpServer` + `WebSocketTransformer`) over TLS/local loopback, with HTTP endpoints for file/attachment transfer and health checks.
- **Typed Envelope (`HostEnvelope`)**: `type` (`request | response | event | error`), `method` (dotted namespace e.g. `project.list`, `conversation.send`, `git.getChanges`, `runner.start`, `permission.respond`, `events.resume`), `requestId`, monotonic `seq`, and `payload`.
- **Resilience**:
  - Client tracks `lastSeenSeq` and sends `events.resume(afterSeq)` on reconnect to replay missed events without duplicates.
  - Application-level `ping`/`pong` liveness checks (10s interval, dual-probe on mobile foreground resume, inspired by Paseo).
  - Command idempotency via `commandId` receipts (inspired by T3 Code).

## 4. Architectural Decisions (ADRs)
- **ADR-001 (Signals over Riverpod/BLoC)**: Use `signals` (`Signal`, `Computed`, `SignalBuilder`) for fine-grained reactive UI state.
- **ADR-002 (Drift + SQLite Event/Projection Hybrid)**: Use Drift for authoritative Host state (projects, conversations, execution runs, runtime requests, baselines, layouts) with monotonic sequence numbers.
- **ADR-003 (Structured Provider Protocols First)**: Prefer `acp` (`agy acp`, `opencode acp`), JSON-RPC (`codex app-server`), and `stream-json` (`claude -p --output-format stream-json`) over PTY/ANSI scraping.
- **ADR-004 (Custom `multi_split_view` Docking Tree)**: Use `multi_split_view` backed by a JSON-serializable `DockNode` tree (`DockSplit` | `DockTabs`) for deterministic layout persistence, avoiding fragile third-party docking packages.
