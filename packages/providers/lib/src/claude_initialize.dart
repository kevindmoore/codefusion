import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/io.dart';
import 'package:providers/src/provider_environment.dart';

/// A model Claude Code offers, as the model picker shows it.
typedef ClaudeModel = ({String id, String label, List<String> levels});

/// Claude Code's answer to the SDK's `initialize` control request: its
/// commands, its models and more. It answers before any prompt, so no model
/// turn is run. Settings files are off (as for an interactive turn), so the
/// user's SessionStart hooks don't fire for a lookup.
abstract final class ClaudeInitialize {
  static const _requestId = 'codefusion-initialize';

  /// The `initialize` response, or null when Claude Code gave none.
  static Future<Map<String, Object?>?> request({
    required String executablePath,
    required PlatformEnv platform,
    Map<String, String>? environment,
    String? workingDirectory,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final command = ProcessCommand.resolve(executablePath, const [
      '-p',
      '--setting-sources',
      '',
      '--output-format',
      'stream-json',
      '--input-format',
      'stream-json',
      '--verbose',
    ], platform: platform);
    final process = await Process.start(
      command.executable,
      command.arguments,
      workingDirectory: workingDirectory,
      environment: command.environmentFor(
        ProviderEnvironment.forChild(environment),
      ),
      includeParentEnvironment: false,
      runInShell: false,
    );
    unawaited(process.stdin.done.catchError((Object _) {}));
    unawaited(process.stderr.drain<void>().catchError((Object _) {}));
    try {
      process.stdin.writeln(
        jsonEncode({
          'type': 'control_request',
          'request_id': _requestId,
          'request': {'subtype': 'initialize'},
        }),
      );
      await process.stdin.flush();
      final reply = await process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .map(_decodeObject)
          .firstWhere(
            (m) =>
                m != null &&
                m['type'] == 'control_response' &&
                (m['response'] as Map?)?['request_id'] == _requestId,
            orElse: () => null,
          )
          .timeout(timeout);
      return ((reply?['response'] as Map?)?['response'] as Map?)
          ?.cast<String, Object?>();
    } finally {
      ProcessStopper.stop(process);
    }
  }

  /// The models in an `initialize` [response]: the aliases (`opus`,
  /// `sonnet`, ...) labelled with the version each runs now, such as
  /// "Claude Opus 5.6". The one Claude Code recommends comes first, since
  /// the first is the default for new chats. The earlier versions follow,
  /// under their full ids (`claude-opus-5-5`), grouped by family in the
  /// aliases' order; the app shows those in a submenu.
  static List<ClaudeModel> parseModels(Map<String, Object?> response) {
    final entries = [
      for (final m in (response['models'] as List?) ?? const [])
        if (m is Map && m['value'] is String) m.cast<String, Object?>(),
    ];
    String? resolved(Map<String, Object?> m) => m['resolvedModel'] as String?;
    final recommended = [
      for (final m in entries)
        if (m['value'] == 'default') resolved(m),
    ].firstOrNull;
    final models = [
      for (final m in entries)
        if (m['value'] != 'default') m,
    ];
    final aliases = [
      for (final m in models)
        if (resolved(m) != null && resolved(m) != m['value']) m,
    ];
    final current = [
      ...aliases.where((m) => resolved(m) == recommended),
      ...aliases.where((m) => resolved(m) != recommended),
    ];
    // An id an alias already runs would only repeat that alias.
    final running = {for (final m in aliases) resolved(m)};
    final earlier = [
      for (final m in models)
        if (!aliases.contains(m) && !running.contains(m['value'])) m,
    ];
    final families = {for (final m in current) _family(m)};
    final ordered = [
      ...current,
      for (final f in families) ...earlier.where((m) => _family(m) == f),
      ...earlier.where((m) => !families.contains(_family(m))),
    ];
    return [
      for (final m in ordered)
        (
          id: m['value']! as String,
          label: _label(m),
          levels: m['supportsEffort'] == false
              ? const <String>[]
              : [
                  for (final l
                      in (m['supportedEffortLevels'] as List?) ?? const [])
                    if (l is String) l,
                ],
        ),
    ];
  }

  /// "Opus" for "Claude Opus 5.6".
  static String _family(Map<String, Object?> m) =>
      _label(m)
          .replaceFirst(RegExp('^claude ', caseSensitive: false), '')
          .split(' ')
          .first;

  static String _label(Map<String, Object?> m) {
    final name = (m['displayName'] as String?)?.trim();
    if (name == null || name.isEmpty) return m['value']! as String;
    return name.toLowerCase().startsWith('claude') ? name : 'Claude $name';
  }

  static Map<String, Object?>? _decodeObject(String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('{')) return null;
    try {
      final raw = jsonDecode(trimmed);
      return raw is Map ? raw.cast<String, Object?>() : null;
    } catch (_) {
      return null;
    }
  }
}
