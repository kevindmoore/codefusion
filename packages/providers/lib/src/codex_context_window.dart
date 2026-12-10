import 'dart:convert';
import 'dart:io';

import 'package:core/io.dart';

/// The context window of a Codex model, read from Codex's own model list
/// (`~/.codex/models_cache.json`), so it follows whatever Codex ships.
/// `null` when the model or the file is unknown: the chip then shows the
/// token count without a percentage.
class CodexContextWindow {
  const CodexContextWindow._();

  /// [model] is the model the turn asked for; without one, the `model` line
  /// of `~/.codex/config.toml` (what `codex exec` falls back to) is used.
  static int? lookup(String? model, {String? codexHome}) {
    final home =
        codexHome ??
        Platform.environment['CODEX_HOME'] ??
        PlatformEnv.current.inHome(['.codex']);
    final slug = model ?? _configuredModel('$home/config.toml');
    if (slug == null) return null;
    try {
      final json = jsonDecode(
        File('$home/models_cache.json').readAsStringSync(),
      );
      final models = json is Map ? json['models'] : json;
      if (models is! List) return null;
      for (final m in models) {
        if (m is Map && m['slug'] == slug) {
          final window = m['context_window'];
          return window is int && window > 0 ? window : null;
        }
      }
    } catch (_) {}
    return null;
  }

  static String? _configuredModel(String path) {
    try {
      final match = RegExp(
        r'^model\s*=\s*"([^"]+)"',
        multiLine: true,
      ).firstMatch(File(path).readAsStringSync());
      return match?.group(1);
    } catch (_) {
      return null;
    }
  }
}
