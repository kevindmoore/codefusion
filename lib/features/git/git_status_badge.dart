import 'package:codefusion/app/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// A small tinted square holding a git status letter (M, A, D, ?, S).
class GitStatusBadge extends StatelessWidget {
  const GitStatusBadge({super.key, required this.label, this.color});

  final String label;

  /// Overrides the color derived from [label].
  final Color? color;

  /// The semantic color for a git porcelain status letter.
  static Color colorFor(BuildContext context, String status) {
    final cf = context.cfColors;
    return switch (status) {
      'A' || '?' => cf.added,
      'D' => cf.removed,
      _ => cf.modified,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = color ?? colorFor(context, label);
    return Container(
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c),
      ),
    );
  }
}
