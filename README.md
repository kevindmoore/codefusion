# CodeFusion

A modular, multi-model AI development workspace built 100% in Dart and Flutter.

## Architecture
- **`services/host`**: Persistent Dart Host daemon owning AI provider processes, generic process runners, Git/worktree baselines & diffs, Drift SQLite state, pairing, and WebSocket RPCs.
- **Root (`lib/`)**: CodeFusion Desktop (Flutter Material 3 + `Signals` + `multi_split_view` docking + graphical diff viewer + runner/memory panels).
- **`apps/mobile`**: Lightweight Flutter mobile remote-control client sharing the same Host protocol contracts.
- **`packages/core`**: Freezed + `json_serializable` domain models and `HostEnvelope` / `HostMethods` contracts.
- **`packages/persistence`**: Drift SQLite database (`Projects`, `Conversations`, `RunnerConfigs`, `WorkspaceLayouts`, `MemoryEntries`, `PairedDevices`).
- **`packages/providers`**: Unified `AiProviderAdapter` + Claude Code (`stream-json`), Codex (`exec --json`), Antigravity (`agy acp`), OpenCode (`opencode acp`), and LM Studio (`dio`) adapters.
- **`packages/intelligence`**: Built-in `StandardContextCompiler` + optional `LifeOsAdapter` (gracefully absent when not installed).
- **`packages/connectivity`**: `PairingCodec` (`#offer=`) and `X25519` + `ChaCha20-Poly1305` `EncryptedChannel`.
- **`packages/host_client`**: Shared WebSocket client with monotonic sequence tracking and `events.resume`.

## Running
- **Start Host**: `cd services/host && dart run bin/codefusion_host.dart`
- **Run Desktop**: `flutter run -d macos`
- **Run Mobile**: `cd apps/mobile && flutter run`
- **Benchmark Git Diff**: `cd services/host && dart run bin/benchmark_git_diff.dart`
