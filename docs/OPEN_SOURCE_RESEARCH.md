# Open-Source Research, Porting Strategy & Dependencies

## 1. Inspected Repositories (Exact Revisions & Licenses)

| Repository | Commit SHA | License & Copyright | Relevance to CodeFusion |
|---|---|---|---|
| `t3code` | `177005df6218c4bc340540cced89671cd5af18b1` | **MIT** — Copyright (c) 2026 T3 Tools Inc. | **High**: Multi-provider `ProviderAdapterV2`, Codex `app-server` & ACP clients, non-invasive `GIT_INDEX_FILE` checkpoints, two-phase `git diff --raw --numstat -z`, external editor registry & JetBrains `--column` (0-based) launcher. |
| `paseo` | `dc66f296dac36805d6ab5f860a14185928cf2efa` | **Apache-2.0** — Copyright (c) 2025-present Mohamed Boudra | **High**: Persistent daemon lifecycle, `ConnectionOfferV2` QR pairing, `Noise_NK_25519_ChaChaPoly_SHA256` E2EE relay, WebSocket liveness & backpressure, mobile local-first `ReplicaCache`. |
| `LifeOS` | `94bd8f25a2d4375f7e98be17b3a87acee3691be5` | **MIT** — Copyright (c) 2025-2026 Daniel Miessler | **High**: `lifeos.ts` launcher, `LIFEOS_SYSTEM_PROMPT.md`, `Cortex` memory, `CODEX/Bridge.ts` & `HERMES/RenderSoul.ts` multi-provider context compilers & policy guards. |
| `prometeu` | `2a4210cc2e40c98cbadcffeea12e2a2480787b1e` | **MIT** — Copyright (c) 2026 Gustavo Brancaglione | **Medium**: Canonical conversation event V1 reducer, rolling prefix-hash diff comment re-anchoring, unified-to-split diff row alignment, process-group `killpg` + env sanitization. |
| `cdesktop` | `75bd015e88f9797d785c9fabcfca03c7151fd5cc` | **Apache-2.0** — Copyright 2026 cdesktop contributors | **Medium**: Per-path worktree creation locks, `.git/worktrees/*/gitdir` orphan cleanup, `protect_paths` guard, RFC 6902 patch streaming for tool logs. |
| `Maestro` | `f9ba4de3d48e849a14fe58948323e1768d78f91e` | **AGPL-3.0** — Pedram Amini | **Excluded from code porting** due to AGPL-3.0 copyleft; UX concepts only (diagonal-quadrant drop zones, hunk context trimming). |

## 2. Dart Porting Strategy
- **Zero JS/Rust/Node backend**: Port only data models, state machines, diff/hash algorithms, and protocol codecs to pure Dart (`Freezed` + `json_serializable`).
- **Maintain attribution**: Include a `THIRD_PARTY_NOTICES.md` file when porting specific algorithms (e.g., Paseo's Noise_NK test vectors, T3 Code's checkpoint/diff logic, Prometeu's rolling-hash comment anchoring).

## 3. Evaluated Dart & Flutter Dependencies

| Category | Package | Status / Verification | Notes |
|---|---|---|---|
| **UI** | `material_ui` (`^1.1.0`) | Verified (`flutter analyze` clean) | Required replacement for deprecated `flutter/material.dart` on Flutter 3.50.1. |
| **State** | `signals` (`^7.1.0`) | Verified (`SignalBuilder`) | Use `SignalBuilder` instead of deprecated `Watch`. |
| **Database** | `drift` + `sqlite3_flutter_libs` | Recommended | Type-safe SQLite with migrations and reactive streams. |
| **Models / DI / Net** | `freezed`, `json_serializable`, `get_it`, `auto_route`, `dio` | Standard stack | Already partially configured in root `pubspec.yaml`. |
| **Docking** | `multi_split_view` (`^3.6.2`) | Verified in `desktop_ui_poc` | Paired with custom `DockNode` JSON tree + tabs; avoids unmaintained `docking` forks. |
| **Multi-Window** | `desktop_multi_window` / `window_manager` | Phase 2 PoC candidate | Needed for detached floating windows across multiple monitors. |
| **Syntax & Code View** | `re_editor` + `re_highlight` (`^0.0.3`) | Verified (`re_highlight` resolved) | Virtualized line rendering for large source files; 90+ languages. |
| **Diffing** | Custom Myers/Git unified parser + `diff_match_patch` | Verified in `host_runner_poc` | Git `--numstat` + `--patch` for file diffs; `diff_match_patch` for intra-line word/char highlights. |
| **Host Server & WS** | `shelf`, `shelf_web_socket`, `web_socket_channel` | Verified in `host_runner_poc` | Standard Dart HTTP/WebSocket stack. |
| **FS & Process** | `watcher` (`^1.2.1`), `dart:io` `Process` | Verified | `Process.start(..., runInShell: false)`. |
| **Security & Crypto** | `cryptography`, `flutter_secure_storage` | Recommended | X25519 + ChaCha20-Poly1305 for Noise_NK; Keychain/Keystore for tokens. |
| **Desktop OS** | `local_notifier` | Recommended | Native macOS/Windows/Linux notifications. |
