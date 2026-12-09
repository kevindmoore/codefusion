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
