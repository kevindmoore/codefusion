# Workspace, Git Code Review, Runners & External Tools

## 1. Modular Desktop Workspace
Validated in [docking_workspace.dart](file:///Users/kevin/Projects/FlutterApps/codefusion/prototypes/desktop_ui_poc/lib/docking_workspace.dart):
- **Panel Registry**: Every tool (`Projects`, `AI Conversation`, `Changed Files`, `Graphical Diff Viewer`, `File Explorer`, `Source Viewer`, `Git History`, `Agent Activity`, `App Runner`, `App Logs`, `Test Results`, `Diagnostics`, `Tasks`, `Memory & Context`, `Settings`) registers via `WorkspacePanelDescriptor`.
- **Recursive Layout Tree**: `DockSplit` (horizontal/vertical fractional weights) + `DockTabs` (tabbed panel IDs + active index), rendered via `multi_split_view` and serialized as JSON per workspace layout and per project.
- **Floating Windows**: Phase 2 will pair `DockNode` detachment with `desktop_multi_window` / `window_manager` for multi-monitor support.

## 2. Git, Worktrees & Graphical Code Review
Validated in [git_service.dart](file:///Users/kevin/Projects/FlutterApps/codefusion/prototypes/host_runner_poc/lib/git_service.dart) and [diff_review_panel.dart](file:///Users/kevin/Projects/FlutterApps/codefusion/prototypes/desktop_ui_poc/lib/diff_review_panel.dart):
- **Zero-AI Deterministic Diffing**:
  1. Capture immutable `GitBaseline` before assignment (`executionDir`, `branch`, `baseSha`, pre-existing dirty files).
  2. Two-phase diff: `git diff --numstat --name-status <baseSha>` for fast tree/list population (<500ms target), then `git diff -U3 <baseSha> -- <file>` on selection.
  3. Non-invasive checkpoints (ported from T3 Code): temporary `GIT_INDEX_FILE` + `git write-tree` + `git commit-tree` under `refs/codefusion/checkpoints/...` so committed changes remain reviewable even when the working tree is clean.
- **Immediate Non-Modal Review**: Clicking any file in `ChangedFilesPanel` (tree or flat list, searchable) immediately updates `GraphicalDiffViewer` (inline or side-by-side, line numbers, green additions, red deletions, collapsible unchanged sections).
- **Worktree Policy**: Default to current directory/branch. Create worktrees only for concurrent implementation agents or explicit isolation. Always resolve diffs and external editor paths against the assignment's `executionDir`.

## 3. Generic Process Runner & Development Modules
Validated in [process_runner.dart](file:///Users/kevin/Projects/FlutterApps/codefusion/prototypes/host_runner_poc/lib/process_runner.dart):
- **Engine**: Pure Dart `GenericProcessRunner` (`Process.start(..., runInShell: false)`) supporting start, stop (SIGTERM -> SIGKILL), restart, stdout/stderr streaming, stdin input, timeouts, duration tracking, and concurrent processes.
- **Declarative Modules**: JSON/YAML schemas generate configuration forms (text, number, bool, select, dynamic select, file/dir path, env vars, secrets, argument lists) without modifying the core runner.
- **Flutter Module (First Full Module)**: Wraps `flutter devices --machine` (verified live: 4 devices detected), `flutter run --machine` (hot reload/restart), `flutter analyze`, and `flutter test --machine`. A custom runner and basic web runner validate platform-agnosticism.

## 4. External IDE Integration
- **Discovery & Launch**: Checks `PATH`, `/Applications/*.app`, and JetBrains Toolbox scripts (`/Users/kevin/Library/Application Support/JetBrains/Toolbox/scripts/idea`, verified present).
- **Line/Column Mapping**: JetBrains IDEs use `--line <1-based> --column <0-based> <path>` (subtract 1 from 1-based editor columns); VS Code/Cursor/Antigravity use `--goto <path>:<line>:<col>`.
