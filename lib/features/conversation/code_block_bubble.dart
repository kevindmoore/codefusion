import 'dart:async';

import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/git/syntax_highlighter.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A fenced block in a reply. Shell commands show as a compact command
/// bubble (`$ command` with Run and Copy on its right); other code gets a
/// header with its language and a Copy button in the top right corner.
class CodeBlockBubble extends StatelessWidget {
  const CodeBlockBubble({
    super.key,
    required this.lang,
    required this.code,
    this.onRunCommand,
  });

  final String lang;
  final String code;

  /// Types the command into the Terminal. Null hides the Run button.
  final void Function(String command)? onRunCommand;

  static const shellLangs = {'', 'bash', 'sh', 'shell', 'zsh', 'console'};

  bool get isShell => shellLangs.contains(lang.toLowerCase());

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = code.trimRight();
    final decoration = BoxDecoration(
      color: scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: scheme.outlineVariant),
    );

    if (isShell) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: decoration,
        child: Row(
          // Buttons stay in the top right corner when the command wraps
          // onto several lines.
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Not part of the command: a selection skips it.
            SelectionContainer.disabled(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  r'$',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: monoFallback,
                    fontSize: 12.5,
                    color: scheme.outline,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontFamilyFallback: monoFallback,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ),
            if (onRunCommand != null)
              IconButton(
                tooltip: 'Run in Terminal',
                icon: const Icon(Icons.play_arrow, size: 16),
                visualDensity: VisualDensity.compact,
                onPressed: () => onRunCommand!(code),
              ),
            CopyIconButton(text: text, tooltip: 'Copy Code'),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: decoration,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
            color: scheme.surfaceContainerLow,
            child: Row(
              children: [
                SelectionContainer.disabled(
                  child: Text(
                    lang,
                    style: TextStyle(fontSize: 11, color: scheme.outline),
                  ),
                ),
                const Spacer(),
                CopyIconButton(text: text, tooltip: 'Copy Code'),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text.rich(
                CodeSyntaxHighlighter.instance.highlightLine(
                  text,
                  filePath: 'code.$lang',
                  isDark: isDark,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small copy button that shows a check mark for a moment after copying.
class CopyIconButton extends StatefulWidget {
  const CopyIconButton({
    super.key,
    required this.text,
    required this.tooltip,
    this.icon = Icons.copy_outlined,
    this.dense = false,
  });

  final String text;
  final String tooltip;
  final IconData icon;

  /// Smaller icon and tap area, for use inside a line of text.
  final bool dense;

  @override
  State<CopyIconButton> createState() => _CopyIconButtonState();
}

class _CopyIconButtonState extends State<CopyIconButton> {
  bool _copied = false;
  Timer? _reset;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    setState(() => _copied = true);
    _reset?.cancel();
    _reset = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dense = widget.dense;
    return IconButton(
      tooltip: _copied ? 'Copied' : widget.tooltip,
      icon: Icon(
        _copied ? Icons.check : widget.icon,
        size: dense ? 12 : 14,
        color: _copied ? scheme.primary : scheme.onSurfaceVariant,
      ),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.all(dense ? 2 : 4),
      constraints: dense
          ? const BoxConstraints.tightFor(width: 20, height: 20)
          : const BoxConstraints(minWidth: 28, minHeight: 28),
      style: dense
          ? const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap)
          : null,
      onPressed: _copy,
    );
  }
}
