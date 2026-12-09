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
