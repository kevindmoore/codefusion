import 'package:codefusion/features/conversation/code_block_bubble.dart';
import 'package:codefusion/features/conversation/file_reference.dart';
import 'package:material_ui/material_ui.dart';

/// A file reference link (`path:line`) with a copy button beside it.
///
/// Tapping the chip opens the file; the copy button puts the full [path] on
/// the clipboard (no line suffix) and briefly shows a check mark. On narrow
/// screens the label ellipsizes so the copy button always stays visible.
class FileLinkChip extends StatelessWidget {
  const FileLinkChip({super.key, required this.path, this.onOpen, this.line});

  final String path;
  final int? line;
  final VoidCallback? onOpen;

  static const copyTooltip = FileReference.copyTooltip;

  @override
  Widget build(BuildContext context) {
    final label = line == null ? path : '$path:$line';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: ActionChip(
            avatar: onOpen == null
                ? const Icon(Icons.description_outlined, size: 12)
                : const Icon(Icons.open_in_new, size: 12),
            label: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11),
            ),
            visualDensity: VisualDensity.compact,
            onPressed: onOpen,
          ),
        ),
        CopyIconButton(text: path, tooltip: copyTooltip),
      ],
    );
  }
}
