import 'package:codefusion/app/app_theme.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Compact summary bar above the conversation composer showing changed file
/// counts, +/- line totals, and a button to open the review panels.
class TurnReviewSummaryBar extends StatelessWidget {
  const TurnReviewSummaryBar({
    super.key,
    required this.files,
    required this.onReview,
  });

  final List<GitChangedFile> files;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cf = context.cfColors;
    var additions = 0;
    var deletions = 0;
    for (final file in files) {
      additions += file.additions;
      deletions += file.deletions;
    }

    final countLabel = files.length == 1
        ? '1 file changed'
        : '${files.length} files changed';

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
      child: Material(
        color: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onReview,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(
                        countLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '+$additions',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'monospace',
                          color: cf.added,
                        ),
                      ),
                      Text(
                        '-$deletions',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'monospace',
                          color: cf.removed,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onReview,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                  icon: const Icon(Icons.difference_outlined, size: 15),
                  label: const Text('Review', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
