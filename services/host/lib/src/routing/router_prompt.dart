import 'package:codefusion_host/src/routing/router_unavailable.dart';
import 'package:codefusion_host/src/routing/routing_table.dart';

/// What the router model said about one request.
typedef Classification = ({
  String kind,
  int tier,
  double confidence,
  String reason,
});

/// The instructions, answer schema and answer checks every router backend
/// shares (the local OpenAI-compatible server and the Claude CLI), so both
/// classify the same way. Measured in `research/router_spike`.
abstract final class RouterPrompt {
  static const systemPrompt = '''
You route coding-assistant requests by the kind of work and how much work they
need. Judge the work implied, not how long or emphatic the message is.

Kinds:
question = asks about the code or project; no change requested. A question
    asking for options, trade-offs, advice or how to approach something is
    design, not question.
mechanical = a change fully specified by the request (typo, rename, label,
    setting value).
build = implement, extend, refactor or migrate code, UI or tests.
debug = find and fix the cause of a bug, crash, slowness or flaky behavior,
    including "why is X happening" about a defect.
design = architecture, redesign, system design, planning or review where the
    approach itself must be decided.

Tiers:
1 = a short factual question answered by reading one or two files, or a
    trivial edit in one spot (typo, rename, label).
2 = routine change in one area (small feature, focused bug fix, one test), or
    a question that needs reading across several files.
3 = multi-file change, debugging an unclear cause, or a feature touching
    several layers.
4 = broad refactor, architecture or design change, migration across the whole
    codebase, or security-critical work.

Use the project size: the same request is more work in a larger codebase.
A short reply, an attachment (a path starting with @/) or "here is the
screenshot" continues the earlier work: judge it by the earlier request shown
under "Earlier request", not by its own length.
Reply with JSON only:
{"kind": "<kind>", "tier": 1-4, "confidence": 0-1, "reason": "<= 10 words"}.''';

  /// JSON schema of the answer.
  static const schema = {
    'type': 'object',
    'properties': {
      'kind': {'type': 'string', 'enum': RoutingTable.kinds},
      'tier': {
        'type': 'integer',
        'enum': [1, 2, 3, 4],
      },
      'confidence': {'type': 'number'},
      'reason': {'type': 'string', 'maxLength': 60},
    },
    'required': ['kind', 'tier', 'confidence', 'reason'],
    'additionalProperties': false,
  };

  /// The user message: project size, the earlier request, and the request.
  static String userMessage(
    String prompt, {
    int? trackedFiles,
    String? earlierRequest,
  }) =>
      '${trackedFiles == null ? '' : 'Project: $trackedFiles tracked files.\n'}'
      '${earlierRequest == null ? '' : 'Earlier request: $earlierRequest\n'}'
      'Request: $prompt';

  /// Checks a decoded answer. Never trusts the model: throws
  /// [RouterUnavailable] for an unknown kind or a tier outside 1–4.
  static Classification fromAnswer(Map<Object?, Object?> answer) {
    final kind = answer['kind'];
    final tier = answer['tier'];
    if (kind is! String || !RoutingTable.kinds.contains(kind)) {
      throw RouterUnavailable('router returned an unknown kind');
    }
    if (tier is! int || tier < 1 || tier > 4) {
      throw RouterUnavailable('router returned an invalid tier');
    }
    final conf = answer['confidence'];
    final reason = answer['reason'];
    return (
      kind: kind,
      tier: tier,
      confidence: conf is num ? conf.toDouble().clamp(0.0, 1.0) : 0.5,
      reason: reason is String
          ? (reason.length > 80 ? reason.substring(0, 80) : reason)
          : '',
    );
  }
}
