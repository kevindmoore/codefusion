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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.difference_outlined, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Changed Files on This Turn (${files.length})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: onReviewAll,
                  icon: const Icon(Icons.rate_review_outlined, size: 15),
                  label: const Text('Review', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final f in files.take(12))
              InkWell(
                onTap: () => onReviewFile(f),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Text(
                        f.status,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: f.status == 'D'
                              ? Colors.red
                              : (f.status == 'A' || f.status == '?'
                                    ? Colors.green
                                    : Colors.amber),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          f.path,
                          style: const TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '+${f.additions} -${f.deletions}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (files.length > 12)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '+${files.length - 12} more files',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
