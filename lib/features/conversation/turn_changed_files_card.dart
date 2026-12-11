import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/conversation/code_block_bubble.dart';
import 'package:codefusion/features/conversation/file_reference.dart';
import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:codefusion/features/git/git_status_badge.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

class TurnChangedFilesCard extends StatelessWidget {
  const TurnChangedFilesCard({
    super.key,
    required this.files,
    required this.onReviewAll,
    required this.onReviewFile,
  });

  final List<GitChangedFile> files;
  final VoidCallback onReviewAll;
  final ValueChanged<GitChangedFile> onReviewFile;

  static const _maxRows = 12;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cf = context.cfColors;
    final shown = files.take(_maxRows).toList();
    return Container(
      margin: const EdgeInsets.fromLTRB(MessageBubble.assistantIndent, 4, 0, 8),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Changed Files on This Turn (${files.length})',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: onReviewAll,
                icon: const Icon(Icons.rate_review_outlined, size: 14),
                label: const Text('Review', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) Divider(color: scheme.outlineVariant),
            InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
              onTap: () => onReviewFile(shown[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    GitStatusBadge(label: shown[i].status),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        shown[i].path,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontFamily: 'monospace',
                          fontFamilyFallback: monoFallback,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '+${shown[i].additions}',
                            style: TextStyle(color: cf.added),
                          ),
                          const TextSpan(text: ' '),
                          TextSpan(
                            text: '−${shown[i].deletions}',
                            style: TextStyle(color: cf.removed),
                          ),
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        fontFamilyFallback: monoFallback,
                      ),
                    ),
                    const SizedBox(width: 6),
                    SelectionContainer.disabled(
                      child: CopyIconButton(
                        text: shown[i].path,
                        tooltip: FileReference.copyTooltip,
                        dense: true,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
          ],
          if (files.length > _maxRows)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '+${files.length - _maxRows} more files',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}
