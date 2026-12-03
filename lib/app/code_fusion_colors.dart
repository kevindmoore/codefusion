import 'package:material_ui/material_ui.dart';

/// Semantic colors that Material's [ColorScheme] has no slot for: git/diff
/// states and agent status. Read them with `context.cfColors`.
@immutable
class CodeFusionColors extends ThemeExtension<CodeFusionColors> {
  const CodeFusionColors({
    required this.added,
    required this.removed,
    required this.modified,
    required this.info,
    required this.warning,
  });

  final Color added;
  final Color removed;
  final Color modified;
  final Color info;
  final Color warning;

  /// Soft row fill for added diff lines.
  Color get addedTint => added.withValues(alpha: 0.13);

  /// Soft row fill for removed diff lines.
  Color get removedTint => removed.withValues(alpha: 0.13);

  static const dark = CodeFusionColors(
    added: Color(0xFF4CC38A),
    removed: Color(0xFFF2555A),
    modified: Color(0xFFE8B04B),
    info: Color(0xFF7C8CFF),
    warning: Color(0xFFF0883E),
  );

  static const light = CodeFusionColors(
    added: Color(0xFF1F9D63),
    removed: Color(0xFFD93B41),
    modified: Color(0xFFB7791F),
    info: Color(0xFF4F5BD5),
    warning: Color(0xFFC2581C),
  );

  @override
  CodeFusionColors copyWith({
    Color? added,
    Color? removed,
    Color? modified,
    Color? info,
    Color? warning,
  }) => CodeFusionColors(
    added: added ?? this.added,
    removed: removed ?? this.removed,
    modified: modified ?? this.modified,
    info: info ?? this.info,
    warning: warning ?? this.warning,
  );

  @override
  CodeFusionColors lerp(ThemeExtension<CodeFusionColors>? other, double t) {
    if (other is! CodeFusionColors) return this;
    return CodeFusionColors(
      added: Color.lerp(added, other.added, t)!,
      removed: Color.lerp(removed, other.removed, t)!,
      modified: Color.lerp(modified, other.modified, t)!,
      info: Color.lerp(info, other.info, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
    );
  }
}

extension CodeFusionThemeContext on BuildContext {
  CodeFusionColors get cfColors =>
      Theme.of(this).extension<CodeFusionColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? CodeFusionColors.dark
          : CodeFusionColors.light);
}
