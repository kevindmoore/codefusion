import 'package:core/src/models/conversation.dart';

/// One limit on an account, such as "Weekly" for "Gemini models".
class ProviderLimit {
  const ProviderLimit({
    required this.name,
    required this.used,
    this.group,
    this.resetsAt,
  });

  /// "5-hour", "Weekly".
  final String name;

  /// Which models share it ("Gemini models"), when the provider groups them.
  final String? group;

  /// How much is used, 0 to 1.
  final double used;

  final DateTime? resetsAt;

  int get percent => (used * 100).round().clamp(0, 100);

  Map<String, Object?> toJson() => {
    'name': name,
    if (group != null) 'group': group,
    'used': used,
    if (resetsAt != null) 'resetsAt': resetsAt!.toIso8601String(),
  };

  factory ProviderLimit.fromJson(Map<String, Object?> json) => ProviderLimit(
    name: json['name'] as String? ?? '',
    group: json['group'] as String?,
    used: (json['used'] as num?)?.toDouble() ?? 0,
    resetsAt: DateTime.tryParse(json['resetsAt'] as String? ?? ''),
  );
}

/// What one provider's account has left, for the usage pop-up.
class ProviderUsageReport {
  const ProviderUsageReport({
    required this.provider,
    required this.label,
    this.limits = const [],
    this.plan,
    this.note,
    this.error,
    this.asOf,
  });

  final ProviderKind provider;

  /// "Claude", "Codex", "Antigravity".
  final String label;
  final List<ProviderLimit> limits;

  /// The subscription, when the provider says ("prolite").
  final String? plan;

  /// Anything else worth knowing ("2 free limit resets available").
  final String? note;

  /// Why the limits could not be read ("Codex is not installed").
  final String? error;

  /// When the numbers were read. Claude's come from its last reply, so they
  /// can be older than the others.
  final DateTime? asOf;

  Map<String, Object?> toJson() => {
    'provider': provider.name,
    'label': label,
    'limits': [for (final l in limits) l.toJson()],
    if (plan != null) 'plan': plan,
    if (note != null) 'note': note,
    if (error != null) 'error': error,
    if (asOf != null) 'asOf': asOf!.toIso8601String(),
  };

  factory ProviderUsageReport.fromJson(Map<String, Object?> json) =>
      ProviderUsageReport(
        provider:
            ProviderKind.values.asNameMap()[json['provider']] ??
            ProviderKind.claudeCode,
        label: json['label'] as String? ?? '',
        limits: [
          for (final l in (json['limits'] as List?) ?? const [])
            if (l is Map) ProviderLimit.fromJson(l.cast<String, Object?>()),
        ],
        plan: json['plan'] as String?,
        note: json['note'] as String?,
        error: json['error'] as String?,
        asOf: DateTime.tryParse(json['asOf'] as String? ?? ''),
      );
}
