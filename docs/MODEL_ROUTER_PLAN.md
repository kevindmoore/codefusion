# Model Router ("Auto" mode) — Plan

Status (2026-12-03): Auto built at Kevin's request, skipping the shadow-only
phase. Done: "Auto" in the provider dropdown (first pill; it hides the model and
effort pills), kind × tier routing table
(defaults in `RoutingCells`; user edits stored as changed rows in
`router.json` → `routingTable` and edited in Settings → Router model → Edit
routing table), Fable daily cap (`fableDailyCap`, default 5, 0 = none; counted
in memory, so it restarts with the Host), Settings → Router model (URL, model
list, key, timeout, thinking off, Allow Fable, Test connection), the routing line
shown in the conversation before the turn runs, fallback, low-confidence and
failed-turn escalation. Cross-provider (Kevin, 2026-12-03): Auto works from any
provider and a cell is `provider/model:effort`, so a turn can
run on Claude, Codex, Antigravity, OpenCode or LM Studio. When the provider
changes, the Host moves the conversation to it (model stays Auto), starts a new
session and passes a handoff summary of recent messages; a cell naming a
provider the Host can't run falls back to the default cell. Defaults are still
the Claude rows from Kevin's guide. The table travels inside the router config
(`router.getConfig`/`router.saveConfig`), not separate `routing.*` methods. Not
yet: decision history/report, non-Claude default cells, header "next model"
preview.

Update (2026-12-06): **Claude Haiku is the built-in default router** (Kevin
approved after spike round 4: 78% model match, 1 under-route). The Host runs
`claude -p --model haiku` through the user's signed-in CLI
(`ClaudeCliClassifier`): tools, settings, MCP, slash commands and session files
off, `--effort low`, cwd = system temp, `ProviderEnvironment.forChild` with
`includeParentEnvironment: false` (paid API keys removed; never an API key),
`runInShell: false`, same system prompt and JSON schema as the local router
(`RouterPrompt`), answer read from `structured_output`, killed after 15 s. Any
failure takes the usual fallback (last decision, or build/tier 2). `--bare` is
not used: it skips the keychain, so the CLI would be signed out.
`router.json` has `backend` (`claude` | `local`) and `claudeModel` (default
`haiku`). A file saved before `backend` existed stays `local` when it names a
server URL and model; no file (or one without a router model) means `claude`.
`localModel` (local coding turns on OpenCode) is independent of the backend and
still looks its model up on `baseUrl`. `router.status` tells the app whether
Auto can run (Claude backend: Claude Code installed, from the Host's cached
provider availability; local: server and model set); the model picker shows
Auto only then, and marks a conversation already on Auto "Auto (unavailable)".
Settings → Router model is a choice between "Claude Haiku (uses your Claude
plan, ~3 s per decision)" and "Local model server" (server fields shown only
for local). The local-server sections below remain accurate for `local`.

## Goal

When a conversation is set to **Auto**, the Host picks the model and effort for each
turn from the request's complexity, so simple turns run cheap and fast and hard turns
get the strongest model. The user can always see what was picked and why, and can
override it.

Success means:

- Auto picks the same tier the user would have picked manually in most turns
  (target ≥ 80% agreement once shadow data exists; see Evaluation).
- Routing adds well under a second to a turn (target set by the Phase 0 spike), and
  never blocks a turn when the classifier is unavailable.
- No paid API is required. Classification runs on the user's Claude plan
  (Haiku through the signed-in CLI, the default since 2026-12-06) or on a model
  server the user chooses
  and configures (normally local); CodeFusion hard-codes no machine, path or model.

## What the reference repo actually does

`google-gemma/cookbook/apps/antigravity-hybrid-orchestrator` (Apache-2.0) is **not a
per-request router**. It has no classifier, no complexity score, and no escalation.
The split is fixed by pipeline phase: cloud Gemini runs once to write a JSON plan from
AST skeletons (signatures only), then local Gemma does every build, critique and test
step, gated by test pass counts with revert-on-no-improvement.

Ideas worth taking:

- Send the big model only a compact skeleton; keep bulk work on cheaper models.
- Gate outcomes on objective signals (tests, failed turns), not model self-assessment.
- Always have a hard-coded fallback when the cloud or classifier step fails.

Ideas not to copy: silently defaulting to option 1 when the critic's output can't be
parsed, and having no timeouts on steps. We take the ideas only; no code is ported.

## Key design decisions

**1. Route model + effort inside the conversation's provider by default.**
Switching provider mid-conversation drops the native session (`nativeSessionId`) and
forces a lossy handoff prompt. Switching model within Claude Code is safe (`--model`
with `--resume`), and Codex/agy expose effort levels. So Auto changes model and effort
per turn, and only chooses a provider on the **first turn of a new conversation**
(and only if cross-provider routing is enabled; see open questions).

**2. Never silently retry a turn on a bigger model.**
Unlike chat, agent turns edit files and run commands. "Try small, then re-run big"
would apply side effects twice. Escalation is forward-only: the *next* turn moves up
a tier after a failure, and the UI offers "Retry with stronger model" as an explicit
user action.

**3. An embedded model judges complexity; surface statistics do not.**

Prompt length, word counts and keyword lists are not used. A three-word prompt
("refactor everything") can be the hardest turn of the day. Meaning is judged only
by a small model on a **local model server the user already runs and configures**.
CodeFusion connects to it; it does not install, launch or bundle one.

- **What the model sees:** the prompt, the last two turns in brief, and project facts
  that change what a request means. "Refactor everything" in a 12-file repo is not
  the same job as in a 2,000-file repo. Those facts are tracked file count, main
  languages, whether a worktree is active, and the previous turn's outcome.
- **What it returns:** strict JSON, requested with a JSON schema where the server
  supports it, and always validated by CodeFusion:

  ```json
  {"tier": 1, "confidence": 0.0, "reason": "<= 12 words"}
  ```

  Tiers: 1 = question or trivial edit, 2 = routine change in one area,
  3 = multi-file change or debugging, 4 = broad refactor, architecture or
  high-risk change.
- **Outcome rules (deterministic, not about meaning):** if the previous turn failed,
  the next turn goes at least one tier higher. Below a confidence floor, round up
  one tier, since under-routing costs more than over-routing.
- **Fallback:** if no router endpoint is configured, it's unreachable, it times out,
  or it returns invalid output, use the conversation's last tier (tier 2 for a new
  conversation) and log why. Auto still works; it just stops adapting until the
  endpoint is back.

**3a. Bring your own model server.**

The user sets up their local model server however they like; CodeFusion only
connects to it. Nothing about any particular machine is hard-coded.

- **One protocol: the OpenAI-compatible chat API** (`GET /v1/models`,
  `POST /v1/chat/completions`). LM Studio, Ollama (its `/v1` endpoint), llama.cpp's
  `llama-server`, vLLM, LocalAI and others all speak it, so one client covers them.
  No per-vendor code paths.
- **Configured by the user in Settings → Router model:**
  - Base URL (for example `http://127.0.0.1:1234/v1` or a LAN machine).
  - Model ID, picked from the list the server's `/v1/models` returns.
  - Optional API key, stored like the Host access token, never logged.
  - Timeout (default 2 s) and a "Test connection" button that sends one sample
    prompt and shows the returned tier and latency.
- **Detect, never assume.** A "Find local servers" button probes the well-known
  default ports of common servers on loopback and lists what answers. The user
  picks one; nothing is saved without that choice. Those defaults are suggestions in
  one table, not configuration.
- **Structured output, capability-tolerant.** Send `response_format` with the JSON
  schema. If the server rejects it, retry once without it and rely on the prompt
  plus validation. Remember the result per endpoint so later calls skip the probe.
  Invalid JSON is a fallback, not an error.
- **Thinking models.** Some models (Gemma 4 31B in LM Studio) spend the whole token
  budget on reasoning and return no JSON. A per-endpoint "Reasoning effort"
  setting (default: not sent; "none" offered) passes the standard
  `reasoning_effort` field. If the server rejects it, the same one-retry rule
  applies. A response ending with `finish_reason: length` and empty content is
  reported as "model is thinking; set reasoning effort to none".
- **Model choice is the user's.** The docs list the Phase 0 results
  (`research/router_spike/RESULTS.md`) as a "known good" table, not a hard-coded
  default. A small model is fastest; reusing a large model already loaded for
  coding is the most accurate at about 1 s per turn.
- **Remote endpoints.** A non-loopback URL must be `https://`, matching the rule the
  client already enforces for the Host connection, because prompts contain code.
- **Stage 2, trained classifier (later, once shadow data exists).** Logged decisions,
  manual model picks and overrides become labeled examples. With a few hundred, a
  small classifier on sentence embeddings, served by the same endpoint's
  `/v1/embeddings`, may beat the zero-shot prompt. It ships only if it scores
  better on the labeled set.

This fits AGENTS.md: the Host stays 100% Dart, talks HTTP through `dio`, and owns no
model process.

**Unverified until the Phase 0 spike:** which servers honor `response_format`
JSON schema, which small models are accurate enough, and typical latency. My
expectation is under a second per decision for a sub-2B model on Apple Silicon. The
spike measures it rather than assuming.

**4. Route on kind of work and tier, through a table the user can edit.**
(Revised 2026-12-03 after Kevin's model guide.) Difficulty alone doesn't pick the
model: Sonnet is the first choice for everyday coding and Fable for root-cause
work at similar difficulty. The classifier returns
`{kind, tier, confidence, reason}`, where kind is one of `question`,
`mechanical`, `build`, `debug`, `design`. A per-provider routing table maps
`(kind, tier)` to `(model, effort)`. Default for Claude Code, seeded from Kevin's
guide and stored as data, not code:

| Kind | Tier 1 | Tier 2 | Tier 3 | Tier 4 |
|------|--------|--------|--------|--------|
| question | Haiku | Sonnet | Opus | Opus |
| mechanical | Haiku | Sonnet | Sonnet | Opus |
| build | Sonnet | Sonnet | Opus | Opus · xhigh |
| debug | Sonnet | Sonnet | Opus | Fable* |
| design | Sonnet | Opus | Opus | Fable* |

\* Fable cells apply only while "Allow Fable" is on (default off) and its daily cap
is not used up; otherwise they fall back to Opus · xhigh, and the chip says so.
Fable uses the subscription allowance fastest.

Phase 0 results for kind + tier are in `research/router_spike/RESULTS.md`.
Effort per cell is user-set; defaults are medium for tiers 1–2 and high for tier 3.

Other providers keep a tier-only ladder until they have more than one model
worth choosing between:

| Tier | Claude Code | Codex | agy |
|------|-------------|-------|-----|
| 1 | haiku · high | default model · low | flash-class · low |
| 2 | sonnet · medium | default model · medium | default · medium |
| 3 | sonnet · high | default model · high | default · high |
| 4 | opus · xhigh | default model · xhigh | strongest · high |

A table or ladder entry whose model is no longer discovered is skipped to the next lower tier.

**5. Overrides always win and are recorded.**
The user's manual pick for a turn wins over Auto. A manual change right after an Auto
turn is recorded as disagreement, which is the main evaluation signal.

## Architecture

```
Composer (Auto) ──conversation.send──▶ HostAgentHandler
                                          │
                                          ▼
                                  TurnRouter.decide()
                          ┌───────────────┼────────────────┐
                    TurnContext       ComplexityClassifier  RoutingPolicy + RoutingTable
                    (project facts,   (user's OpenAI-compat (outcome rules, pure Dart)
                     last outcome)     server, validated
                                       JSON)
                                          │
                                          ▼
                     RoutingDecision {tier, model, effort, reason, source}
                          │                         │
                 ProviderTurnRequest        routing_decisions table (drift)
                          │                         │
                 agent.delta event ──▶ UI chip "Auto → Sonnet · high · reason"
```

Placement:

- `packages/routing/` (new, pure Dart, no Flutter): `TurnContext`,
  `RoutingPolicy`, `RoutingTable` (kind × tier, or tier-only ladder),
  `RoutingDecision` (freezed), and the
  `ComplexityClassifier` interface. Fully unit-testable with a fake classifier.
- `services/host/lib/src/routing/`: `RouterEndpointConfig` (base URL, model,
  key, timeout; persisted in drift), `OpenAiCompatClassifier` (implements
  `ComplexityClassifier` over `dio`, schema with one retry without it),
  `LocalServerProbe` (the "Find local servers" scan), `TurnRouter` (wires context,
  classifier and policy), `HostRoutingHandler` (endpoint and ladder get/save,
  test connection, decision history).
- `packages/core`: `Conversation.routingMode` (`manual` | `auto`), new
  `HostMethods` (`routing.getTable`, `routing.saveTable`, `routing.history`),
  `RoutingDecision` in the `agent.delta` working event.
- `packages/persistence`: `routing_tables` and `routing_decisions` tables, plus a
  schema migration.
- `lib/features/conversation/`: "Auto" option in `ConversationModelPicker`,
  decision chip on the turn, "Retry with stronger model" action, routing-table editor in
  Settings.

All files stay under 500 lines, one public class per file, `runInShell: false`.

**Related cleanup (separate task, same principle).** Existing code already assumes
one machine's setup: `LmStudioAdapter` defaults to `http://127.0.0.1:1234`, and
`ModelDiscoveryService` and `providers.dart` look for `~/.local/bin/agy` and
`~/.lmstudio/bin/lms`. The same user-configured endpoint settings should replace
these, so the LM Studio provider can point at any OpenAI-compatible server.

## Phases

**Phase 0: Runtime spike (time-boxed, about half a day).**
A throwaway Dart script sends ~30 hand-written prompts covering all four tiers
(including short-but-hard ones like "refactor everything" and long-but-easy ones)
to any OpenAI-compatible endpoint and model given on the command line. Run it
against 2–3 small models on at least two different servers (for example Ollama and
LM Studio) to prove the client isn't tied to one. A larger model can be run on the
same set as a reference judge, to tell ambiguous prompts from small-model mistakes.
The script and prompt set are kept as the regression fixture. *Done when:* a short report gives load time, p50/p95 decision
latency, RAM use, and tier accuracy per model, plus one recommended model. If no
model reaches about 70% on this set, stop and revisit before building further.

**Phase 1: Embedded classifier in shadow mode (no behavior change).**
Add `packages/routing`, the Host routing files, the `routing_decisions` table,
and run the classifier on every turn without applying it. Log its tier, confidence,
latency and any fallback next to the model you actually used. Each turn in the
conversation shows a small label with the model and effort that ran it, plus the
router's suggestion in shadow mode ("Sonnet · high — router: tier 3 → Opus").
*Done when:*
classifier failures (not loaded, timeout, invalid output) are covered by tests with
a fake classifier; a CLI (`dart run services/host/bin/routing_report.dart`) prints
agreement between the shadow tier and your actual tier.

**Phase 2: Auto mode, opt-in per conversation.**
`routingMode` field, routing table with defaults, picker "Auto", decision chip, forward-only
escalation after a failed turn, manual override recording.

**Model visibility (Kevin's requirement).** The model actually used is always on
screen, never only in logs:

- Every turn carries a chip with the provider, model and effort that ran it, for
  example "Auto → Opus · high · tier 4". It comes from the Host's `RoutingDecision`
  and the provider's reported model, not from what the client asked for.
- Hovering or tapping the chip shows the router's reason, confidence, latency and
  router model.
- If routing fell back (router offline, timeout, invalid output), the chip says so:
  "Auto (fallback) → Sonnet · medium".
- The conversation header shows the model the next turn will use, so "Auto" is
  never a mystery before you send.
- Manual turns show the same chip without the "Auto →" prefix.

*Done when:* an
end-to-end host test with a recording adapter shows tier 1 and tier 4 prompts reach
the adapter with the table's model/effort; widget tests show the chip for auto,
fallback and manual turns and the header's next-turn model; a failed
turn moves the next turn up one tier.

**Phase 3: Routing-table editor and tuning.**
Settings page for the ladder, report view of agreement and override rate, threshold
tuning from real data. *Done when:* agreement ≥ 80% on the shadow set, or the gap is
explained and accepted.

**Phase 4: Local execution (Kevin, 2026-12-04).**
Status (2026-12-03): **routing built; one live local turn verified** (Gemma 31B
at 32768 context read and edited a file through OpenCode in 94 s; the first try
failed at 8192 context).
`RouterEndpointConfig.localModel` / `localCells` (default question 1–2,
mechanical 1); `TurnRouter` sends those cells to `openCode/<localModel>` when
the router's server lists the model (`LocalModelCheck`, 30 s cache), and uses
the routing table when it doesn't, when OpenCode isn't registered, or on the
turn after a failed one. Settings → Router model → Local model finds OpenCode
models the server serves (`router.localModels`) and warns when LM Studio
loaded one with under 32768 tokens of context. The first live turn
(`packages/providers/test/opencode_local_live_test.dart`) failed because LM
Studio had Gemma 31B loaded with 8192 tokens, too few for OpenCode's
instructions and tools; that error now reads as a fix-it message.

When the router judges a turn simple enough, Auto runs it on a local model
instead of a subscription model. Two local models, two jobs:

- **Router model: small and always loaded.** Classifying a turn needs a small
  instruct model (a few billion parameters at most), not the 31B Gemma. It answers
  in well under a second and leaves memory for the coding model. Settings →
  Router model already lets the user pick it; the setup screen should suggest
  a small one from the server's model list.
- **Coding model: the large local model** (today, Gemma 4 31B in LM Studio).
  It does the work on the turns the table sends to it.

*The gap:* the LM Studio provider is chat only (`supportsStreamingTools:
false`). It can answer questions but cannot read files, edit them or run
commands, so it can't do a coding turn. Two ways to close it:

1. **Recommended: run local coding through OpenCode.** OpenCode is already a
   provider (ACP, with tool calls and permission prompts) and can use any
   OpenAI-compatible server as its model provider. A table cell such as
   `opencode/lmstudio/google/gemma-4-31b` then gets a real agent loop with
   CodeFusion's permission rules. Cell parsing already allows slashes in the
   model id. Needed: write or check OpenCode's provider config for the user's
   local server (the same base URL as the router, chosen by the user, never
   hard-coded), and list those models in the routing-table editor.
2. Build a tool loop into the LM Studio adapter (read, edit, search, run).
   More code to own and secure; only worth it if OpenCode can't be used.

*Routing:* local cells are opt-in. Suggested starting rows: `question` tiers 1–2
and `mechanical` tier 1 go local; everything else stays on subscription
models until the failure-after-route rate shows the local model copes. A
local turn that fails moves the next turn up a tier, the same as any other.

*Memory:* both models stay loaded at once. The router must not be unloaded to
make room for the coding model, or every turn pays a reload (the load-abort
problem seen on 2026-12-03). Setup checks the server reports both as loaded
and warns when they won't fit.

*Done when:* an Auto turn the table sends local runs through OpenCode on the
local model with permission prompts working; the routing line shows "Auto →
OpenCode · gemma-4-31b (local)"; with the local server down, the turn falls
back to the default cell and says so.

**Later, optional: plan/execute split** (the reference repo's pattern). A tier-4
turn could plan on the strongest model and hand execution to tier 2. Only worth doing
if Phase 3 data shows tier-4 turns are long and mostly mechanical.

## Evaluation

- Shadow agreement: classifier tier vs the tier of the model the user picked.
- Override rate in Auto: manual changes within one turn of an Auto pick.
- Failure-after-route rate per tier (a tier-1 turn that fails was under-routed).
- Classifier latency p50/p95 and fallback rate.
- Labeled set: 50–100 real prompts from the shadow log, hand-labeled once, kept as a
  regression fixture for classifier or rubric changes.

## Risks

- **Under-routing a hard turn** wastes a turn and can leave half-done edits.
  Mitigation: forward escalation, conservative default (tier 2), and a confidence
  floor below which the policy rounds up.
- **The user's server changes underneath us.** Models get unloaded, swapped or
  renamed, or the server isn't running. Mitigation: per-decision timeout and
  fallback, a status dot next to "Auto" (connected / fallback), the model ID and
  endpoint recorded in each decision row, and a clear "model not found" message.
- **Cold model load.** Some servers load a model on first request (many seconds).
  Mitigation: the first call after a long idle uses fallback while a background
  warm-up request runs; the timeout is user-configurable.
- **Server differences.** JSON-schema support varies. Mitigation: the one-retry
  capability check above, and validation that never trusts the server's output.
- **Table rot** as model names change. Mitigation: resolve against
  `ModelDiscoveryService` each turn; skip missing entries.
- **Subscription limits**: Auto could burn the Opus allowance. Mitigation: per-tier
  daily cap setting (later), visible in the report.

## Open questions for Kevin

1. **Router model for your own testing.** The app never picks or downloads one; the
   user configures it. For the Phase 0 spike, you pull 2–3 small instruct models
   into whichever server you prefer (Ollama or LM Studio). Recommendation: one
   Gemma and one Qwen model under 2B parameters.
2. **Cross-provider routing on new conversations.** Allow Auto to pick the provider
   on turn 1, or stay within the provider the user selected? Recommendation: stay
   within the provider for v1.
3. **Default routing table.** Is the kind × tier table above right? Fable sits in
   two tier-4 cells behind "Allow Fable" (default off) and a daily cap.
4. **Start point.** Recommendation: build Phases 0–1 first and run in shadow for a
   week of real use before turning Auto on.
