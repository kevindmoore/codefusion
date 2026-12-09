import 'dart:io';

import 'package:codefusion_host/src/routing/local_model_check.dart';
import 'package:codefusion_host/src/routing/openai_compat_classifier.dart';
import 'package:codefusion_host/src/routing/provider_limit_checker.dart';
import 'package:codefusion_host/src/routing/router_classifier.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/router_unavailable.dart';
import 'package:codefusion_host/src/routing/routing_table.dart';
import 'package:core/core.dart';

typedef ClassifyFn = Future<Classification> Function(
  RouterEndpointConfig config, {
  required String prompt,
  int? trackedFiles,
  String? earlierRequest,
});

/// Picks the provider, model and effort for an Auto turn.
///
/// Policy on top of the router model's answer:
/// - confidence below [confidenceFloor] rounds the tier up one;
/// - the turn after a failed turn in the same conversation moves up one tier;
/// - if the router is unavailable, the conversation's last decision is reused,
///   or `build`/tier 2 for a new conversation. A turn is never retried silently.
class TurnRouter {
  TurnRouter({
    required this.configStore,
    ClassifyFn? classify,
    Future<int?> Function(String workingDirectory)? countTrackedFiles,
    DateTime Function()? now,

    /// Whether the local server has the local model; see [LocalModelCheck].
    Future<bool> Function(RouterEndpointConfig config, String model)?
    localModelServed,

    /// Optional account-limit checker so Auto switches to another model when
    /// the chosen one is nearly out of quota.
    this._limitChecker,
  }) : _classify = classify ?? RouterClassifier().classify,
       _countTrackedFiles = countTrackedFiles ?? gitTrackedFileCount,
       _now = now ?? DateTime.now,
       _localServed =
           localModelServed ??
           LocalModelCheck(listModels: OpenAiCompatClassifier().listModels)
               .isServed;

  static const confidenceFloor = 0.5;

  static final _attachment = RegExp(r'(^|\s)@/');

  final RouterConfigStore configStore;
  final ClassifyFn _classify;
  final Future<int?> Function(String) _countTrackedFiles;
  final DateTime Function() _now;
  final ProviderLimitChecker? _limitChecker;
  final Future<bool> Function(RouterEndpointConfig, String) _localServed;

  final Map<String, ({String kind, int tier})> _lastByConversation = {};
  final Set<String> _failedLastTurn = {};

  /// Fable turns chosen today (local date). Kept in memory, so it restarts
  /// with the Host.
  String _fableDay = '';
  int _fableCount = 0;

  int _fableUsedToday() {
    final n = _now();
    final day = '${n.year}-${n.month}-${n.day}';
    if (day != _fableDay) {
      _fableDay = day;
      _fableCount = 0;
    }
    return _fableCount;
  }

  Future<RoutingDecision> decide({
    required String conversationId,
    required String prompt,
    required String workingDirectory,

    /// Whether this Host can run a provider; a cell naming one it can't
    /// falls back to the default cell. `null` means all can run.
    bool Function(ProviderKind provider)? providerAvailable,

    /// The user's previous request in this conversation, so a follow-up such
    /// as "here is the screenshot" is judged by the work it continues.
    String? earlierRequest,

    /// Whether running on OpenCode would move a conversation that already
    /// has turns on another provider. The local model then gets the whole
    /// conversation as a summary on top of OpenCode's own instructions,
    /// which overflows its context, and it lacks the earlier work, so such
    /// turns use the routing table instead.
    bool takesOverConversation = false,
  }) async {
    final config = await configStore.load();
    final escalate = _failedLastTurn.contains(conversationId);
    final sw = Stopwatch()..start();
    String kind;
    int tier;
    String reason = '';
    double? confidence;
    final notes = <String>[];
    var fallback = false;

    if (!config.isConfigured) {
      fallback = true;
      notes.add('router not set up (Settings → Router model)');
    } else if (config.backend == RouterBackend.claude &&
        providerAvailable != null &&
        !providerAvailable(ProviderKind.claudeCode)) {
      fallback = true;
      notes.add('router needs the Claude CLI, which is not installed');
    }
    Classification? c;
    if (!fallback) {
      try {
        c = await _classify(
          config,
          prompt: prompt,
          trackedFiles: await _countTrackedFiles(workingDirectory),
          earlierRequest: earlierRequest,
        );
      } on RouterUnavailable catch (e) {
        fallback = true;
        notes.add(e.message);
      } catch (e) {
        fallback = true;
        notes.add('router error');
        stderr.writeln('CodeFusion: router error for $conversationId: $e');
      }
    }
    sw.stop();

    if (c != null) {
      kind = c.kind;
      tier = c.tier;
      reason = c.reason;
      confidence = c.confidence;
      if (c.confidence < confidenceFloor && tier < 4) {
        tier++;
        notes.add('low confidence, raised a tier');
      }
    } else {
      final last = _lastByConversation[conversationId];
      kind = last?.kind ?? 'build';
      tier = last?.tier ?? 2;
    }
    // A message that attaches a file (`@/path`) is usually the next step of
    // the work before it ("here is the screenshot"), and says too little
    // about its own difficulty to be routed down on its own.
    final last = _lastByConversation[conversationId];
    if (c != null && last != null && _attachment.hasMatch(prompt)) {
      if (tier < last.tier) {
        kind = last.kind;
        tier = last.tier;
        notes.add('attachment continues earlier work, kept tier');
      }
    }
    if (escalate && tier < 4) {
      tier++;
      notes.add('last turn failed, raised a tier');
    }
    if (!fallback) {
      _lastByConversation[conversationId] = (kind: kind, tier: tier);
    }

    final local = config.runsLocally(kind, tier)
        ? await _localTarget(
            config,
            escalate: escalate,
            takesOverConversation: takesOverConversation,
            providerAvailable: providerAvailable,
            notes: notes,
          )
        : null;
    var target =
        local ?? _tableTarget(config, kind, tier, providerAvailable, notes);
    if (local == null && _limitChecker != null) {
      target = await _applyLimitFallback(
        config: config,
        tier: tier,
        target: target,
        providerAvailable: providerAvailable,
        notes: notes,
      );
    }
    if (target.provider == ProviderKind.claudeCode && target.model == 'fable') {
      _fableUsedToday();
      _fableCount++;
    }
    return RoutingDecision(
      kind: kind,
      tier: tier,
      provider: target.provider,
      model: target.model,
      effort: target.effort,
      reason: reason,
      confidence: confidence,
      fallback: fallback,
      note: notes.isEmpty ? null : notes.join('; '),
      routerModel: fallback ? null : config.routerModel,
      latencyMs: fallback ? null : sw.elapsedMilliseconds,
    );
  }

  /// The local model for a cell the user chose to run locally, or `null`
  /// (with a note saying why) when it can't run this turn.
  Future<RoutingTarget?> _localTarget(
    RouterEndpointConfig config, {
    required bool escalate,
    required bool takesOverConversation,
    required bool Function(ProviderKind)? providerAvailable,
    required List<String> notes,
  }) async {
    if (escalate) {
      notes.add('last turn failed, not using the local model');
      return null;
    }
    if (takesOverConversation) {
      notes.add(
        'conversation runs on another provider, not using the local model',
      );
      return null;
    }
    if (providerAvailable != null &&
        !providerAvailable(ProviderKind.openCode)) {
      notes.add('OpenCode not available, not using the local model');
      return null;
    }
    final model = config.localModel.trim();
    if (!await _localServed(config, model)) {
      notes.add('local model not available');
      return null;
    }
    notes.add('local model');
    return (provider: ProviderKind.openCode, model: model, effort: null);
  }

  RoutingTarget _tableTarget(
    RouterEndpointConfig config,
    String kind,
    int tier,
    bool Function(ProviderKind)? providerAvailable,
    List<String> notes,
  ) {
    final cap = config.fableDailyCap;
    final fableAvailable = cap <= 0 || _fableUsedToday() < cap;
    var cell = RoutingTable(config.routingTable).resolve(
      kind,
      tier,
      allowFable: config.allowFable,
      fableAvailable: fableAvailable,
    );
    final picked = cell.target.provider;
    if (providerAvailable != null && !providerAvailable(picked)) {
      // The user's cell names a provider this Host can't run; use the
      // built-in default for the same kind and tier instead.
      cell = RoutingTable().resolve(
        kind,
        tier,
        allowFable: config.allowFable,
        fableAvailable: fableAvailable,
      );
      notes.add('${picked.name} not available, using default');
    }
    if (cell.note != null) notes.add(cell.note!);
    return cell.target;
  }

  /// When [target] is low on account limits, picks the first available
  /// alternative with headroom (preferring other providers in the user's
  /// routing table at the same [tier], then built-in tier-matched fallbacks).
  Future<RoutingTarget> _applyLimitFallback({
    required RouterEndpointConfig config,
    required int tier,
    required RoutingTarget target,
    required bool Function(ProviderKind)? providerAvailable,
    required List<String> notes,
  }) async {
    final used = await _limitChecker!.lowLimitUsed(target);
    if (used == null) return target;

    final pct = (used * 100).round();
    final candidates = _fallbackCandidates(config, tier, target);
    for (final candidate in candidates) {
      if (providerAvailable != null && !providerAvailable(candidate.provider)) {
        continue;
      }
      final candidateUsed = await _limitChecker.lowLimitUsed(candidate);
      if (candidateUsed == null) {
        notes.add(
          '${target.provider.name}/${target.model} low on limits '
          '($pct% used), switched to '
          '${candidate.provider.name}/${candidate.model}',
        );
        return candidate;
      }
    }

    notes.add(
      '${target.provider.name}/${target.model} low on limits '
      '($pct% used), no alternative with headroom available',
    );
    return target;
  }

  List<RoutingTarget> _fallbackCandidates(
    RouterEndpointConfig config,
    int tier,
    RoutingTarget current,
  ) {
    final table = RoutingTable(config.routingTable);
    final tierIdx = tier.clamp(1, 4) - 1;
    final defaultEffort = current.effort ?? (tier <= 2 ? 'medium' : 'high');
    final raw = <RoutingTarget>[
      for (final kind in RoutingTable.kinds)
        if (RoutingCells.parse(table.cells[kind]![tierIdx]) case final t?)
          RoutingTable.fitEffort(t),
      RoutingTable.fitEffort((
        provider: ProviderKind.codex,
        model: 'gpt-6.2-sol',
        effort: defaultEffort,
      )),
      RoutingTable.fitEffort((
        provider: ProviderKind.antigravity,
        model: tier <= 2 ? 'gemini-4-neon' : 'gemini-4-hydrogen',
        effort: defaultEffort,
      )),
      RoutingTable.fitEffort((
        provider: ProviderKind.antigravity,
        model: tier <= 2 ? 'claude-sonnet-5-5' : 'claude-opus-5-5',
        effort: defaultEffort,
      )),
      RoutingTable.fitEffort((
        provider: ProviderKind.claudeCode,
        model: tier <= 2 ? 'sonnet' : 'opus',
        effort: defaultEffort,
      )),
    ];

    final seen = <String>{'${current.provider.name}/${current.model}'};
    final result = <RoutingTarget>[];
    for (final c in raw) {
      // All Claude Code models share the same account limits, so switching
      // between Claude Code models won't relieve a Claude limit.
      if (current.provider == ProviderKind.claudeCode &&
          c.provider == ProviderKind.claudeCode) {
        continue;
      }
      if (c.provider == ProviderKind.claudeCode &&
          c.model == 'fable' &&
          !config.allowFable) {
        continue;
      }
      final key = '${c.provider.name}/${c.model}';
      if (seen.add(key)) result.add(c);
    }
    return result;
  }

  /// Called when an Auto turn ends; a failure raises the next turn's tier.
  void recordOutcome(String conversationId, {required bool failed}) {
    if (failed) {
      _failedLastTurn.add(conversationId);
    } else {
      _failedLastTurn.remove(conversationId);
    }
  }

  /// Number of files `git ls-files` reports, or `null` outside a repository.
  static Future<int?> gitTrackedFileCount(String workingDirectory) async {
    try {
      final r = await Process.run(
        'git',
        ['ls-files'],
        workingDirectory: workingDirectory,
        runInShell: false,
      ).timeout(const Duration(seconds: 2));
      if (r.exitCode != 0) return null;
      final out = r.stdout as String;
      return out.isEmpty ? 0 : '\n'.allMatches(out).length;
    } catch (_) {
      return null;
    }
  }
}
