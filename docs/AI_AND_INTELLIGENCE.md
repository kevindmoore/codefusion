# AI Providers, Conversation Management & Optional Intelligence

## 1. Local Provider Verification Results (Live Evidence)
All four target CLIs were verified locally in an early prototype (`verify_providers.dart`, since removed):

| Provider | Installed Version | Verified Structured Interface | Auth / Subscription Handling |
|---|---|---|---|
| **Claude Code** | `2.1.334` | `claude -p --output-format stream-json --verbose` (NDJSON events: `system:init`, `assistant`, `result:success`); `--resume <id>` | Uses existing Claude subscription OAuth; never inject `ANTHROPIC_API_KEY` silently. |
| **OpenAI Codex** | `codex-cli 0.167.0` | `codex app-server` (JSON-RPC stdio `initialize` verified; `thread/start`, `turn/start`, `item/*/requestApproval`) & `codex exec --json` | Uses existing `~/.codex` auth. |
| **Antigravity CLI** | `1.5.19` | `agy acp` (ACP v1 JSON-RPC stdio verified: `loadSession`, `resume`, `_meta.antigravity.systemPrompt.append`) & `agy -p --output-format stream-json` | Supports `oauth-personal` / `oauth-business` / `agent-platform`. |
| **Grok** | `1.0.116` | `grok agent stdio` (ACP v1 JSON-RPC stdio verified: `session/new`, `session/load`, `reasoning_effort`, permission requests) | Uses the `grok login` sign-in; never passes on `XAI_API_KEY`. Runs with its own settings folder, `~/.codefusion/grok`, so the allow rules in `~/.claude` don't apply. |
| **OpenCode** | `v2.2.6` | `opencode acp` (ACP v1 JSON-RPC stdio verified: `loadSession`, `fork`, `resume`, `list`) & `opencode serve` | Uses `opencode auth` credentials. |
| **LM Studio** | `lms` CLI present | Local OpenAI-compatible HTTP server (`lms server`) via `dio` | Local inference; zero paid API cost. |

## 2. Unified Provider Interface & Switching
- **Adapter Contract**: `ProviderAdapter` exposes `capabilities`, `startSession`, `resumeSession`, `sendTurn`, `cancelTurn`, `respondToPermission`, and `Stream<NormalizedAgentEvent>`.
- **Provider Switching**: CodeFusion owns the `Conversation` record in Drift. Switching providers mid-conversation creates a new native provider session (`nativeSessionId`) and injects a structured handoff summary (user requirements, active rules, decisions, changed files, and pending tasks) without pretending native session IDs are shared.
- **Conversation Lifecycle**: Supports `Idle`, `Working`, `WaitingForPermission`, `WaitingForInput`, `ReviewReady`, `Completed`, and `Failed`. Hiding or archiving a conversation preserves history and never kills a running agent; deleting an active conversation explicitly separates history deletion from agent termination.

## 3. Built-In Shared Context & Optional Intelligence Modes
CodeFusion operates **fully standalone** without any external intelligence framework:
- **Standard Mode**: CodeFusion retrieves relevant project instructions, user preferences, architecture notes, and decisions from Drift/Markdown and passes them to the selected provider.
- **Wrapped Mode**: An optional intelligence adapter (e.g., LifeOS) augments system instructions, memory, rules, and lifecycle hooks while the selected provider executes the work.
- **Supervised Mode**: An optional supervisor coordinates analysis, acceptance criteria, worker delegation, deterministic validation, and independent review.

## 4. LifeOS Integration (Optional)
- **Local Detection**: Verified `~/.claude/LIFEOS` v`8.761.0` (`LIFEOS_SYSTEM_PROMPT.md` = 48,236 bytes, `TOOLS/lifeos.ts` v1.7.36).
- **Capability Matrix (Honest Exposure in GUI)**:
  - **Claude Code**: Full integration (system prompt append, hooks, MCP profiles, Cortex memory, Algorithm).
  - **Codex**: Wrapped integration via `CODEX/Bridge.ts` pattern (`AGENTS.md` + hook bridge + permission mirroring).
  - **Antigravity (`agy`) / OpenCode**: Context & system-prompt wrapped integration (`_meta.antigravity.systemPrompt.append` verified on `agy acp`; Cortex CLI retrieval); native Claude hooks do not apply automatically unless bridged by CodeFusion Host.
- **Safety**: Never auto-install or modify `~/.claude/LIFEOS` without explicit user authorization. If absent, CodeFusion disables LifeOS toggles cleanly with zero errors.
