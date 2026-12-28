import 'dart:convert';

import 'package:core/core.dart';

class PendingPermission {
  const PendingPermission({
    required this.requestId,
    required this.conversationId,
    required this.toolName,
    required this.description,
    this.exactRule,
    this.broadRule,
    this.segmentRules = const [],
    this.alreadyAllowed = const [],
    this.note,
  });

  /// Builds a prompt from a `permission.requested` Host event.
  factory PendingPermission.fromPayload(Map<String, Object?> payload) =>
      PendingPermission(
        requestId: payload['requestId'] as String,
        conversationId: payload['conversationId'] as String,
        toolName: payload['toolName'] as String? ?? 'Tool',
        description: payload['description'] as String? ?? '',
        exactRule: payload['exactRule'] as String?,
        broadRule: _reusable(payload['broadRule'])
            ? payload['broadRule'] as String?
            : null,
        segmentRules: ((payload['segmentRules'] as List?) ?? const [])
            .whereType<String>()
            .where(_reusable)
            .toList(),
        alreadyAllowed: ((payload['alreadyAllowed'] as List?) ?? const [])
            .whereType<String>()
            .toList(),
        note: payload['note'] as String?,
      );

  /// Whether [rule] can match again. One exact command line hardly ever
  /// does, so an older Host's offer to remember one is dropped.
  static bool _reusable(Object? rule) =>
      rule is String && (!rule.startsWith('Bash(') || rule.endsWith('*)'));

  /// Whether there is nothing worth remembering about this shell command, so
  /// it can only be allowed once or denied.
  bool get onceOnly =>
      toolName == 'Bash' &&
      exactRule != null &&
      broadRule == null &&
      segmentRules.isEmpty;

  /// The tool an agent uses to put questions to the user. Such a request is
  /// answered with choices, not allowed or denied.
  static const questionTool = 'AskUserQuestion';

  final String requestId;
  final String conversationId;
  final String toolName;
  final String description;

  bool get isQuestion => toolName == questionTool;

  /// What auto-approve (danger mode) must still leave to the user: the
  /// agent's questions, and `rm -rf` in any form.
  bool get needsUser {
    if (isQuestion) return true;
    if (toolName != 'Bash') return false;
    String? command;
    try {
      final input = jsonDecode(description);
      if (input is Map) command = input['command'] as String?;
    } catch (_) {}
    return isForcedRecursiveRemove(command ?? description);
  }

  /// Rule the Host saves for "Always" on exactly this request, e.g.
  /// `Bash(python3 -c "print(1)")`. `null` from a Host that cannot save rules.
  final String? exactRule;

  /// Broader rule the Host saves for "Always", e.g. `Bash(python3 -c *)`.
  final String? broadRule;

  /// Per-segment rules for compound shell commands (e.g. `cd /tmp && curl ...`),
  /// letting the user toggle individual parts on or off before saving.
  final List<String> segmentRules;

  /// Programs in the command that saved rules already allow (`git`, `tail`).
  /// Shown for context only; they are not offered again.
  final List<String> alreadyAllowed;

  /// Why this command will ask again whatever is remembered, such as
  /// `rm always asks`.
  final String? note;
}
