/// Picks the agent's own answer for what the user decided in CodeFusion.
class AcpPermissionAnswer {
  const AcpPermissionAnswer._();

  /// The `optionId` to send, or `null` when [options] has no fitting one.
  ///
  /// The "once" answer comes first whatever the agent's order: "always"
  /// would make the agent stop asking (Grok lists "don't ask again for bash
  /// commands" first), and CodeFusion keeps the saved rules itself.
  static String? optionId(List<Object?> options, {required bool approved}) {
    final wanted = approved ? 'allow' : 'reject';
    String? other;
    for (final option in options) {
      if (option is! Map) continue;
      final kind = option['kind'];
      final id = option['optionId'];
      if (kind is! String || id is! String || !kind.startsWith(wanted)) {
        continue;
      }
      if (kind == '${wanted}_once') return id;
      other ??= id;
    }
    return other;
  }
}
