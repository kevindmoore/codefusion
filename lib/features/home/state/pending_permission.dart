class PendingPermission {
  const PendingPermission({
    required this.requestId,
    required this.conversationId,
    required this.toolName,
    required this.description,
    this.exactRule,
    this.broadRule,
    this.segmentRules = const [],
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
      );

  final String requestId;
  final String conversationId;
  final String toolName;
  final String description;

  /// Rule the Host saves for "Always" on exactly this request, e.g.
  /// `Bash(python3 -c "print(1)")`. `null` from a Host that cannot save rules.
  final String? exactRule;

  /// Broader rule the Host saves for "Always", e.g. `Bash(python3 -c *)`.
  final String? broadRule;

  /// Per-segment rules for compound shell commands (e.g. `cd /tmp && curl ...`),
  /// letting the user toggle individual parts on or off before saving.
  final List<String> segmentRules;
}
