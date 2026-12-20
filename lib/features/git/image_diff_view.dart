import 'dart:typed_data';

import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a changed image as pictures: before and after, side by side when
/// there is room, stacked on a phone. Git has no text diff for images.
class ImageDiffView extends StatefulWidget {
  const ImageDiffView({
    super.key,
    required this.store,
    required this.filePath,
    this.revision = 0,
  });

  final WorkspaceStore store;
  final String filePath;

  /// Changes when the file may have changed on disk, so the images reload.
  final int revision;

  static const _extensions = {
    'png',
    'jpg',
    'jpeg',
    'gif',
    'webp',
    'bmp',
    'ico',
  };

  /// Whether [path] is an image the Diff panel shows as pictures.
  static bool isImagePath(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0) return false;
    return _extensions.contains(path.substring(dot + 1).toLowerCase());
  }

  @override
  State<ImageDiffView> createState() => _ImageDiffViewState();
}

class _ImageDiffViewState extends State<ImageDiffView> {
  late Future<({Uint8List? before, Uint8List? after, bool tooLarge})?> _images;
  late String _mode;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ImageDiffView old) {
    super.didUpdateWidget(old);
    if (old.filePath != widget.filePath ||
        old.revision != widget.revision ||
        _mode != widget.store.comparisonMode.value.name) {
      _load();
    }
  }

  void _load() {
    _mode = widget.store.comparisonMode.value.name;
    _images = widget.store.changedFileImages(widget.filePath);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _images,
      builder: (context, snap) {
        // A reload keeps showing the previous images instead of a spinner.
        if (snap.connectionState != ConnectionState.done && !snap.hasData) {
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        }
        if (snap.hasError) {
          return _message('Could not load the image: ${snap.error}');
        }
        final images = snap.data;
        if (images == null) return _message('Not connected to the Host.');
        final (:before, :after, :tooLarge) = images;
        if (before == null && after == null) {
          return _message(
            tooLarge
                ? 'This image is too large to show here.'
                : 'No image to show for this file.',
          );
        }
        final sides = [
          if (before != null)
            _Side(label: after == null ? 'Deleted' : 'Before', bytes: before),
          if (after != null)
            _Side(label: before == null ? 'Added' : 'After', bytes: after),
        ];
        return LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 600 && sides.length > 1;
            final children = [for (final s in sides) Expanded(child: s)];
            return Padding(
              padding: const EdgeInsets.all(12),
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: children,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: children,
                    ),
            );
          },
        );
      },
    );
  }

  Widget _message(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}

class _Side extends StatelessWidget {
  const _Side({required this.label, required this.bytes});

  final String label;
  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$label · ${_size(bytes.length)}',
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            // Pinch or scroll to zoom into the picture.
            child: InteractiveViewer(
              maxScale: 8,
              child: Center(
                child: Image.memory(
                  bytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) =>
                      const Text('Not a readable image.'),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _size(int n) => n < 1024
      ? '$n B'
      : n < 1024 * 1024
      ? '${(n / 1024).toStringAsFixed(1)} KB'
      : '${(n / (1024 * 1024)).toStringAsFixed(1)} MB';
}
