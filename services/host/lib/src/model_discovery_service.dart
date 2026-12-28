import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/io.dart';
import 'package:providers/providers.dart';

typedef DiscoveredModel = ({String id, String label, List<String> levels});

class ModelDiscoveryService {
  ModelDiscoveryService({
    this.openCodeExecutable = 'opencode',
    this.grokExecutable,
    this.environment,
    this.timeout = const Duration(seconds: 20),
    Future<List<DiscoveredModel>> Function()? claudeModels,
  }) : _claudeModels =
           claudeModels ??
           (() =>
               ClaudeCodeAdapter(environment: environment)
                   .listModels(timeout: timeout));

  /// Asks Claude Code for its models (tests replace it).
  final Future<List<DiscoveredModel>> Function() _claudeModels;

  /// The `opencode` CLI, found on PATH by default.
  final String openCodeExecutable;

  /// The `grok` CLI; `null` looks in PATH and its installer's folder.
  final String? grokExecutable;

  /// The environment CLIs are started from (the Host's by default), minus
  /// [ProviderEnvironment.paidApiKeys].
  final Map<String, String>? environment;

  /// How long one CLI call may take before it is killed.
  final Duration timeout;

  static const _claudeLevels = ['low', 'medium', 'high', 'xhigh', 'max'];
  static const _levelSuffixes = ['low', 'medium', 'high', 'xhigh', 'max'];

  /// Used only when Claude Code can't be asked (not installed, or an older
  /// version without a model list). The aliases still run the newest
  /// versions; only these names can be out of date.
  static const claudeFallback = <DiscoveredModel>[
    // First is the default for new chats.
    (id: 'opus', label: 'Claude Opus', levels: _claudeLevels),
    (id: 'sonnet', label: 'Claude Sonnet', levels: _claudeLevels),
    (id: 'fable', label: 'Claude Fable', levels: _claudeLevels),
    (id: 'haiku', label: 'Claude Haiku', levels: _claudeLevels),
  ];

  Future<List<DiscoveredModel>> discoverModels(ProviderKind kind) async {
    switch (kind) {
      case ProviderKind.claudeCode:
        // Claude Code lists its models itself, named for the version each
        // alias runs now, so a new release needs no app update.
        try {
          final models = await _claudeModels();
          if (models.isNotEmpty) return models;
        } catch (_) {}
        return claudeFallback;

      case ProviderKind.codex:
        return _discoverCodexModels();

      case ProviderKind.antigravity:
        return _discoverAgyModels();

      case ProviderKind.grok:
        return _discoverGrokModels();

      case ProviderKind.openCode:
        return _discoverOpenCodeModels();

      case ProviderKind.lmStudio:
        return _discoverLmStudioModels();
    }
  }

  Future<List<DiscoveredModel>> _discoverCodexModels() async {
    final cacheFile = File(
      PlatformEnv.current.inHome(['.codex', 'models_cache.json']),
    );
    if (cacheFile.existsSync()) {
      try {
        final jsonMap = (jsonDecode(await cacheFile.readAsString()) as Map)
            .cast<String, Object?>();
        final models = (jsonMap['models'] as List?) ?? const [];
        final parsed = <DiscoveredModel>[];
        for (final m in models) {
          if (m is Map) {
            final slug = m['slug'] as String?;
            final name = m['display_name'] as String?;
            if (slug != null && slug.isNotEmpty) {
              final rawLevels =
                  (m['supported_reasoning_levels'] as List?) ?? const [];
              final levels = <String>[
                for (final item in rawLevels)
                  if (item is Map && item['effort'] is String)
                    item['effort'] as String,
              ];
              parsed.add((
                id: slug,
                label: name ?? slug,
                levels: levels.isNotEmpty ? levels : _claudeLevels,
              ));
            }
          }
        }
        if (parsed.isNotEmpty) return parsed;
      } catch (_) {}
    }
    return const [
      (id: 'gpt-6.2-sol', label: 'GPT-6.2-Sol', levels: _claudeLevels),
    ];
  }

  /// `grok models` asks xAI for the account's models and saves them, with
  /// their effort levels, in a file; its own output has only the ids.
  Future<List<DiscoveredModel>> _discoverGrokModels() async {
    final setup = GrokSetup(environment: environment);
    final env = PlatformEnv(environment: environment);
    try {
      await _run(
        grokExecutable ??
            env.resolveExecutable(
              GrokSetup.executable,
              extraDirs: env.toolInstallDirs,
            ),
        ['models'],
        extra: await setup.prepare(),
      );
      final models = await setup.cachedModels();
      if (models.isNotEmpty) return models;
    } catch (_) {}
    const levels = ['low', 'medium', 'high', 'xhigh'];
    return const [
      (id: 'grok-4.7', label: 'Grok 4.7', levels: levels),
      (id: 'grok-4.6', label: 'Grok 4.6', levels: levels),
    ];
  }

  Future<List<DiscoveredModel>> _discoverAgyModels() async {
    final env = PlatformEnv.current;
    final agyBin =
        env.findExecutable(env.inHome(['.local', 'bin', 'agy'])) ?? 'agy';
    try {
      final res = await _run(agyBin, ['models']);
      if (res != null && res.exitCode == 0) {
        final byBaseId = <String, ({String label, List<String> levels})>{};
        for (final line in res.stdout.split('\n')) {
          final parts = line.split('\t');
          if (parts.length < 2) continue;
          final rawId = parts[0].trim();
          final rawLabel = parts[1].trim();
          if (rawId.isEmpty) continue;

          String baseId = rawId;
          String baseLabel = rawLabel;
          String? level;
          for (final suffix in _levelSuffixes) {
            if (rawId.endsWith('-$suffix')) {
              baseId = rawId.substring(0, rawId.length - suffix.length - 1);
              baseLabel = rawLabel
                  .replaceFirst(
                    RegExp('\\s*\\($suffix\\)\$', caseSensitive: false),
                    '',
                  )
                  .trim();
              level = suffix;
              break;
            }
          }

          final existing = byBaseId[baseId];
          if (existing == null) {
            byBaseId[baseId] = (
              label: baseLabel.isNotEmpty ? baseLabel : baseId,
              levels: level != null ? [level] : <String>[],
            );
          } else if (level != null && !existing.levels.contains(level)) {
            existing.levels.add(level);
          }
        }
        if (byBaseId.isNotEmpty) {
          return [
            for (final entry in byBaseId.entries)
              (
                id: entry.key,
                label: entry.value.label,
                levels: entry.value.levels,
              ),
          ];
        }
      }
    } catch (_) {}
    return const [
      (
        id: 'gemini-4-hydrogen',
        label: 'Gemini 4 Hydrogen',
        levels: ['low', 'medium', 'high'],
      ),
      (
        id: 'gemini-4-neon',
        label: 'Gemini 4 Neon',
        levels: ['low', 'medium', 'high'],
      ),
    ];
  }

  /// Every model id `opencode models` lists (`provider/model`), or none when
  /// OpenCode isn't installed. Local servers' models are in here too, e.g.
  /// `lmstudio/google/gemma-4-31b-qat`.
  Future<List<String>> openCodeModelIds() async {
    final res = await _run(openCodeExecutable, ['models']);
    if (res == null || res.exitCode != 0) return const [];
    return [
      for (final line in res.stdout.split('\n'))
        if (line.trim().contains('/')) line.trim(),
    ];
  }

  /// Runs a provider CLI without paid API keys in its environment. Returns
  /// `null` when it can't start or takes longer than [timeout]; a CLI that
  /// hangs is killed rather than left running.
  Future<({int exitCode, String stdout})?> _run(
    String executable,
    List<String> args, {
    Map<String, String> extra = const {},
  }) async {
    final Process process;
    try {
      process = await Process.start(
        executable,
        args,
        environment: {...ProviderEnvironment.forChild(environment), ...extra},
        includeParentEnvironment: false,
        runInShell: false,
      );
    } catch (_) {
      return null;
    }
    final out = process.stdout.transform(utf8.decoder).join();
    final err = process.stderr.drain<void>().catchError((_) {});
    try {
      final code = await process.exitCode.timeout(timeout);
      // A child that inherited the pipe can hold it open after the exit.
      return (exitCode: code, stdout: await out.timeout(timeout));
    } on TimeoutException {
      ProcessStopper.stop(process, force: true);
      return null;
    } catch (_) {
      return null;
    } finally {
      unawaited(err);
    }
  }

  Future<List<DiscoveredModel>> _discoverOpenCodeModels() async {
    final ids = await openCodeModelIds();
    if (ids.isNotEmpty) {
      return [for (final id in ids) (id: id, label: id, levels: const [])];
    }
    return const [
      (id: 'google/gemini-4-argon', label: 'google/gemini-4-argon', levels: []),
    ];
  }

  Future<List<DiscoveredModel>> _discoverLmStudioModels() async {
    final env = PlatformEnv.current;
    final lmsBin =
        env.findExecutable(env.inHome(['.lmstudio', 'bin', 'lms'])) ?? 'lms';
    try {
      final res = await _run(lmsBin, ['ls', '--json']);
      if (res != null && res.exitCode == 0) {
        final decoded = jsonDecode(res.stdout);
        if (decoded is List && decoded.isNotEmpty) {
          final out = <DiscoveredModel>[];
          for (final item in decoded) {
            if (item is Map) {
              final id =
                  (item['modelKey'] ?? item['path'] ?? item['id']) as String?;
              if (id != null && id.isNotEmpty) {
                out.add((id: id, label: id, levels: const []));
              }
            }
          }
          if (out.isNotEmpty) return out;
        }
      }
    } catch (_) {}
    return const [(id: 'local-model', label: 'Local Model', levels: [])];
  }
}
