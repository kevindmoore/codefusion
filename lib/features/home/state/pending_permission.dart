import 'dart:convert';

import 'package:codefusion/features/home/state/destructive_command.dart';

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
  });

  /// Builds a prompt from a `permission.requested` Host event.
  factory PendingPermission.fromPayload(Map<String, Object?> payload) =>
      PendingPermission(
        requestId: payload['requestId'] as String,
        conversationId: payload['conversationId'] as String,
        toolName: payload['toolName'] as String? ?? 'Tool',
        description: payload['description'] as String? ?? '',
        exactRule: payload['exactRule'] as String?,
        broadRule: payload['broadRule'] as String?,
        segmentRules: ((payload['segmentRules'] as List?) ?? const [])
            .whereType<String>()
            .toList(),
        alreadyAllowed: ((payload['alreadyAllowed'] as List?) ?? const [])
            .whereType<String>()
            .toList(),
      );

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
}
