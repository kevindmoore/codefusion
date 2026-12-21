import 'dart:async';
import 'dart:io';

import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/files/line_joined_selection.dart';
import 'package:core/io.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a Markdown file rendered: headings, lists, tables, quotes, links,
/// code blocks and images (GitHub-flavored).
class MarkdownFileView extends StatelessWidget {
  const MarkdownFileView({
    super.key,
    required this.filePath,
    required this.text,
    required this.onOpenFile,
  });

  final String filePath;
  final String text;

  /// Opens another project file a relative link points at.
  final void Function(String path) onOpenFile;

  static const _extensions = {'md', 'markdown', 'mdown', 'mkd'};

  /// Whether [path] is a Markdown file the Files panel shows rendered.
  static bool isMarkdownPath(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot < path.lastIndexOf(Platform.pathSeparator)) {
      return false;
    }
    return _extensions.contains(path.substring(dot + 1).toLowerCase());
  }

  /// Where a relative link in [fromFile] points, or null for web links,
  /// in-page anchors and anything that isn't a path.
  static String? resolveRelativeLink(String fromFile, String href) {
    final uri = Uri.tryParse(href);
    if (uri == null || uri.hasScheme || href.startsWith('#')) return null;
    final relative = Uri.decodeComponent(uri.path);
    if (relative.isEmpty) return null;
    final sep = Platform.pathSeparator;
    final dir = fromFile.substring(0, fromFile.lastIndexOf(sep));
    final parts = <String>[...dir.split(sep)];
    for (final part in relative.split('/')) {
      if (part == '..') {
        if (parts.length > 1) parts.removeLast();
      } else if (part.isNotEmpty && part != '.') {
        parts.add(part);
      }
    }
    return parts.join(sep);
  }

  Future<void> _onTapLink(BuildContext context, String? href) async {
    if (href == null) return;
    final local = resolveRelativeLink(filePath, href);
    if (local != null) {
      onOpenFile(local);
      return;
    }
    final uri = Uri.tryParse(href);
    if (uri == null || !uri.hasScheme) return;
    final opened = await PlatformCommands.current.openUrl(uri);
    if (opened || !context.mounted) return;
    // Phones can't run the open command: copy the link instead.
    await Clipboard.setData(ClipboardData(text: href));
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Link copied: $href', maxLines: 2),
          duration: const Duration(milliseconds: 1500),
        ),
      );
  }

  /// Every style set from the app's theme: the package's fallback reads
  /// Flutter's Material theme, which this app doesn't use (wrong in dark).
  static MarkdownStyleSheet _styleSheet(ThemeData theme, TextStyle mono) {
    final text = theme.textTheme;
    final colors = theme.colorScheme;
    final body = (text.bodyMedium ?? const TextStyle()).copyWith(
      color: colors.onSurface,
      height: 1.5,
    );
    TextStyle heading(TextStyle? s) => (s ?? body).copyWith(
      color: colors.onSurface,
      fontWeight: FontWeight.w600,
    );
    final divider = BorderSide(color: colors.outlineVariant);
    return MarkdownStyleSheet(
      p: body,
      a: body.copyWith(
        color: colors.primary,
        decoration: TextDecoration.underline,
      ),
      em: const TextStyle(fontStyle: FontStyle.italic),
      strong: const TextStyle(fontWeight: FontWeight.bold),
      del: const TextStyle(decoration: TextDecoration.lineThrough),
      code: mono,
      h1: heading(text.headlineSmall),
      h2: heading(text.titleLarge),
      h3: heading(text.titleMedium),
      h4: heading(text.titleSmall),
      h5: heading(body),
      h6: heading(body),
      h1Padding: const EdgeInsets.only(top: 8, bottom: 4),
      h2Padding: const EdgeInsets.only(top: 8, bottom: 4),
      blockSpacing: 10,
      listIndent: 24,
      listBullet: body,
      checkbox: body.copyWith(color: colors.primary),
      blockquote: body.copyWith(color: colors.onSurfaceVariant),
      blockquotePadding: const EdgeInsets.only(left: 12),
      blockquoteDecoration: BoxDecoration(
        border: Border(left: BorderSide(color: colors.outline, width: 3)),
      ),
      codeblockPadding: const EdgeInsets.all(12),
      codeblockDecoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      tableHead: body.copyWith(fontWeight: FontWeight.w600),
      tableHeadAlign: TextAlign.left,
      tableBody: body,
      tableBorder: TableBorder.all(color: colors.outlineVariant),
      // Each column starts at its content's width; a crowded table narrows
      // the long-text columns first instead of splitting the width evenly.
      tableColumnWidth: const IntrinsicColumnWidth(flex: 1),
      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      horizontalRuleDecoration: BoxDecoration(border: Border(top: divider)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Code needs its own colour: without one it is drawn black, which is
    // unreadable in dark mode.
    final mono = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: 12.5,
      color: theme.colorScheme.onSurface,
      // See-through: a span's background paints over the selection
      // highlight, which made selected code look unselected.
      backgroundColor: theme.colorScheme.surfaceContainerHighest.withValues(
        alpha: 0.35,
      ),
    );
    final sep = Platform.pathSeparator;
    // Each block is its own text widget; the wrapper keeps them on separate
    // lines when copied. It sits inside the scroll view: a scroll view
    // gathers its children's selections itself, joined with nothing.
    return SelectionArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: LineJoinedSelection(
          child: MarkdownBody(
            data: text,
            imageDirectory: filePath.substring(0, filePath.lastIndexOf(sep)),
            onTapLink: (_, href, _) => unawaited(_onTapLink(context, href)),
            styleSheet: _styleSheet(theme, mono),
          ),
        ),
      ),
    );
  }
}
