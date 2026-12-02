# CodeFusion Engineering Guidelines (`AGENTS.md`)

## Stack & Conventions
- **100% Dart & Flutter** for all CodeFusion-owned services, host daemon, orchestration, provider adapters, Git/diff logic, process runners, and desktop/mobile clients. Do not introduce a required Node.js, TypeScript, Python, or Rust backend.
- **Flutter SDK**: 3.50.1+ / **Dart SDK**: 3.14.0+.
- **UI**: Use `package:material_ui/material_ui.dart` (Flutter 3.47+ deprecates `package:flutter/material.dart`).
- **State Management**: Use `signals` (`Signal`, `Computed`, `SignalBuilder` — note `Watch` is deprecated in `signals_flutter` 7.1.0). Do not introduce Riverpod, Provider, or BLoC.
- **Persistence**: `drift` (SQLite) for structured application state; human-editable Markdown for shared instructions/rules.
- **Models & Serialization**: `freezed` + `json_serializable`.
- **DI & Routing & HTTP**: `get_it`, `auto_route`, `dio`.
- **File Organization**: Keep every non-generated `.dart` file at **500 lines or fewer**, and keep **one public class per file** with clean `dart format` formatting.

## Architectural Boundaries
- **CodeFusion Host** owns all AI provider processes, application runners, Git operations, worktree tracking, persistent state, and permissions. Closing Desktop or Mobile must never terminate host-owned processes.
- **No AI for deterministic ops**: Git diffs, changed-file trees, file viewing, project switching, runner config, and external editor launching must never invoke an AI model.
- **No implicit shell execution**: Spawn processes with `runInShell: false` and explicit executable + argument arrays.
- **Worktree policy**: Default to the current project directory and branch. Use worktrees only for concurrent implementation agents, isolated experiments, or explicit user request.

## Licensing & Attribution
- Never copy or port code from AGPL-3.0 repositories (e.g., `Maestro`).
- Preserve copyright notices and licenses when adapting MIT (`t3code`, `prometeu`, `LifeOS`) or Apache-2.0 (`paseo`, `cdesktop`) patterns.

## Verification
- Run `dart analyze` / `flutter analyze` (zero issues) and `dart test` / `flutter test` after changes.
- Verify UI changes with widget/integration tests or running app inspection.
