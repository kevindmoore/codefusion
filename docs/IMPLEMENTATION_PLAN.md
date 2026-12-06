# Implementation Plan, PoC Evidence & Acceptance Criteria

## 1. Phase 0 Verification Evidence
- **`prototypes/host_runner_poc` (`dart test` — 4/4 passed)**:
  - `GenericProcessRunner`: concurrent processes, stdout/stderr streaming, stop/cancel, timeout enforcement.
  - `GitService`: worktree discovery, baseline SHA capture, committed-change diffing on a clean worktree, unified diff hunk parsing.
  - `CodeFusionHostServer` / `Client`: WebSocket request/response, monotonic `seq`, disconnect & `events.resume` replay.
- **`bin/verify_providers.dart` (live CLI verification)**:
  - `flutter devices --machine` -> 4 devices detected (`Pixel 5`, `iPhone 13 mini`, `macOS`, `Chrome`).
  - IntelliJ Toolbox `idea` script verified present.
  - LifeOS v`8.761.0` detected read-only (`LIFEOS_SYSTEM_PROMPT.md` = 48,236 bytes).
  - `agy acp` & `opencode acp` -> ACP v1 `initialize` JSON-RPC handshakes succeeded.
  - `codex app-server` -> JSON-RPC `initialize` succeeded.
  - `claude -p --output-format stream-json --verbose` -> `exitCode=0`, structured NDJSON events streamed.
- **`prototypes/desktop_ui_poc` (`flutter analyze` — 0 issues; `flutter test` — 2/2 passed)**:
  - `DockNode` JSON layout serialization/restoration.
  - `DockingWorkspace` with `multi_split_view` + `SignalBuilder`, immediate non-modal `ChangedFilesPanel` -> `GraphicalDiffViewer` selection, inline & side-by-side toggle.

## 2. Prioritized Roadmap (Phases 1–8)
1. **Phase 1 — Dart Host & Shared Foundation**: Dart pub workspace, `core` Freezed contracts, `persistence` Drift SQLite schema, Host WebSocket server, project & conversation registries, basic Desktop shell.
2. **Phase 2 — Desktop Workspace & Conversations**: Full `DockingWorkspace` (drag/drop, split, tabs, `desktop_multi_window` float, layout persistence), project tree, conversation hide/archive/delete, streaming chat UI + permission prompts.
3. **Phase 3 — AI Provider Adapters**: Production Dart adapters for Claude (`stream-json`), Codex (`app-server`), Antigravity (`agy acp`), OpenCode (`acp`), and LM Studio (`dio`), plus provider-switching context handoff.
4. **Phase 4 — Git & Graphical Code Review (Critical Milestone)**: Non-invasive `GIT_INDEX_FILE` checkpoints, two-phase diffing, `re_highlight` syntax-highlighted inline & side-by-side diffs, collapsible unchanged sections, line comments, worktree management, IntelliJ opener.
5. **Phase 5 — Generic Runners & Modules**: Declarative form engine, Flutter module (`run --machine`, hot reload/restart, test/analyze), custom & web runners, application log panel.
   - *Status (2026-12-04):* Flutter runs are driven through the tool's machine protocol (`FlutterMachineSession`): readable log, reload/restart results, graceful `app.stop`, VM service and web URLs. Analyze and Test run as tasks under `<runnerId>:<task>`. Runners can be deleted; statuses are fetched on reconnect; the app keeps the newest 5,000 log lines. The form checks required fields, keeps quoted arguments, and has Environment and web Port (`{port}`) fields (`RunnerConfigBuilder`). Not yet: opening a served URL in the browser, filtering the log panel by runner, and a run against the real Flutter tool (tests use a stand-in).
   - *Added 2026-12-04:* **First-run setup** (`docs/FIRST_RUN_SETUP_PLAN.md`): detect Claude Code, Codex, Antigravity, OpenCode, a local model server, git and Flutter; install or sign in to each from a setup screen. **Local execution in Auto** (`docs/MODEL_ROUTER_PLAN.md`, Phase 4): a small router model picks; simple turns run on the large local model through OpenCode.
6. **Phase 6 — Shared Context & Optional Intelligence**: Built-in Drift/Markdown memory retrieval, Direct/Wrapped/Supervised modes, optional LifeOS adapter.
7. **Phase 7 — Mobile Remote Client**: Android-first Flutter client, QR pairing, `Noise_NK` E2EE, approvals, inline diffs, runner controls, notifications, device revocation.
8. **Phase 8 — Production Readiness**: Security audit, performance benchmarks (<1s project switch, <500ms changed-files, <1s diff render), Drift migrations, macOS/Android packaging, CI pipeline.

## 3. Key Risks & Mitigations
- **Multi-window state sync**: `desktop_multi_window` uses separate isolates; mitigate by having floating windows connect directly to the local Host WebSocket or lightweight isolate bridge.
- **Large diff UI jank**: Mitigate by computing diffs in Host/background isolates, two-phase `--numstat` -> per-file `--patch`, and virtualized `ListView.builder` rendering.
- **Provider CLI drift**: Pin/test structured protocol versions (`acp`, `codex app-server`, `claude stream-json`) in CI contract tests.
