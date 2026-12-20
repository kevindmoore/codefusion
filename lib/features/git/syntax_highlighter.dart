import 'package:codefusion/app/app_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/languages/javascript.dart';
import 'package:re_highlight/languages/json.dart';
import 'package:re_highlight/languages/markdown.dart';
import 'package:re_highlight/languages/python.dart';
import 'package:re_highlight/languages/typescript.dart';
import 'package:re_highlight/languages/yaml.dart';
import 'package:re_highlight/re_highlight.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';

class CodeSyntaxHighlighter {
  CodeSyntaxHighlighter._() {
    _highlight.registerLanguages({
      'dart': langDart,
      'ts': langTypescript,
      'tsx': langTypescript,
      'js': langJavascript,
      'jsx': langJavascript,
      'json': langJson,
      'yaml': langYaml,
      'yml': langYaml,
      'py': langPython,
      'md': langMarkdown,
    });
  }

  static final instance = CodeSyntaxHighlighter._();
  final _highlight = Highlight();

  String? _languageForPath(String filePath) {
    final dot = filePath.lastIndexOf('.');
    if (dot == -1 || dot == filePath.length - 1) return null;
    final ext = filePath.substring(dot + 1).toLowerCase();
    return switch (ext) {
      'dart' ||
      'ts' ||
      'tsx' ||
      'js' ||
      'jsx' ||
      'json' ||
      'yaml' ||
      'yml' ||
      'py' ||
      'md' => ext,
      _ => null,
    };
  }

  TextSpan highlightLine(
    String line, {
    required String filePath,
    required bool isDark,
    double fontSize = 12,
  }) => highlight(line, filePath: filePath, isDark: isDark, fontSize: fontSize);

  /// Highlights [code], which may span many lines. A whole file highlighted
  /// at once keeps comments and strings that cross lines coloured right.
  TextSpan highlight(
    String code, {
    required String filePath,
    required bool isDark,
    double fontSize = 12,
  }) {
    final line = code;
    final baseStyle = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: fontSize,
      color: isDark ? const Color(0xFFABB2BF) : const Color(0xFF383A42),
    );
    final lang = _languageForPath(filePath);
    if (lang == null || line.isEmpty) {
      return TextSpan(text: line, style: baseStyle);
    }

    final result = _highlight.highlight(code: line, language: lang);
    final renderer = TextSpanRenderer(
      baseStyle,
      isDark ? atomOneDarkTheme : atomOneLightTheme,
    );
    result.render(renderer);
    return renderer.span ?? TextSpan(text: line, style: baseStyle);
  }
}
