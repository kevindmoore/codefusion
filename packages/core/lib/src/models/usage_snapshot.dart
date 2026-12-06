/// How full a subscription window is (the Claude 5-hour or 7-day limit).
class UsageWindow {
  const UsageWindow({required this.utilization, this.resetsAt});

  /// 0.0 (unused) to 1.0 (limit reached).
  final double utilization;
  final DateTime? resetsAt;

  int get percent => (utilization * 100).round().clamp(0, 100);

  Map<String, Object?> toJson() => {
    'utilization': utilization,
    if (resetsAt != null) 'resetsAt': resetsAt!.toUtc().toIso8601String(),
  };

  static UsageWindow? fromJson(Object? json) {
    if (json is! Map) return null;
    final u = json['utilization'];
    if (u is! num) return null;
    final resets = json['resetsAt'];
    return UsageWindow(
      utilization: u.toDouble(),
      resetsAt: resets is String ? DateTime.tryParse(resets) : null,
    );
  }
}

/// What a provider reported about usage. Every field is optional because a
/// provider reports them at different moments (the context size on each
/// reply, the limits only occasionally); use [merge] to combine reports.
class UsageSnapshot {
  const UsageSnapshot({
    this.contextTokens,
    this.contextWindow,
    this.model,
    this.fiveHour,
    this.sevenDay,
  });

  /// Tokens the conversation currently occupies.
  final int? contextTokens;

  /// The model's context size in tokens.
  final int? contextWindow;
  final String? model;

  /// Subscription limits; shared by every conversation on the account.
  final UsageWindow? fiveHour;
  final UsageWindow? sevenDay;

  bool get isEmpty =>
      contextTokens == null &&
      contextWindow == null &&
      fiveHour == null &&
      sevenDay == null;

  /// 0.0 to 1.0, or null until both the tokens and the window are known.
  double? get contextFraction {
    final used = contextTokens;
    final size = contextWindow;
    if (used == null || size == null || size <= 0) return null;
    return (used / size).clamp(0.0, 1.0);
  }

  /// This snapshot with every field [newer] reports replacing the old one.
  UsageSnapshot merge(UsageSnapshot newer) => UsageSnapshot(
    contextTokens: newer.contextTokens ?? contextTokens,
    contextWindow: newer.contextWindow ?? contextWindow,
    model: newer.model ?? model,
    fiveHour: newer.fiveHour ?? fiveHour,
    sevenDay: newer.sevenDay ?? sevenDay,
  );

  Map<String, Object?> toJson() => {
    if (contextTokens != null) 'contextTokens': contextTokens,
    if (contextWindow != null) 'contextWindow': contextWindow,
    if (model != null) 'model': model,
    if (fiveHour != null) 'fiveHour': fiveHour!.toJson(),
    if (sevenDay != null) 'sevenDay': sevenDay!.toJson(),
  };

  static UsageSnapshot fromJson(Map<String, Object?> json) => UsageSnapshot(
    contextTokens: (json['contextTokens'] as num?)?.toInt(),
    contextWindow: (json['contextWindow'] as num?)?.toInt(),
    model: json['model'] as String?,
    fiveHour: UsageWindow.fromJson(json['fiveHour']),
    sevenDay: UsageWindow.fromJson(json['sevenDay']),
  );
}
