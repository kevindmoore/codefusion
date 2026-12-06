import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';

typedef DiscoveredModel = ({String id, String label, List<String> levels});

class ModelDiscoveryService {
  static const _claudeLevels = ['low', 'medium', 'high', 'xhigh', 'max'];
  static const _levelSuffixes = ['low', 'medium', 'high', 'xhigh', 'max'];

  Future<List<DiscoveredModel>> discoverModels(ProviderKind kind) async {
    switch (kind) {
      case ProviderKind.claudeCode:
        // Claude Code resolves these official aliases to the current installed versions.
        return const [
          (id: 'sonnet', label: 'Claude Sonnet 5.5', levels: _claudeLevels),
          (id: 'opus', label: 'Claude Opus 5.5', levels: _claudeLevels),
          (id: 'fable', label: 'Claude Fable 5.2', levels: _claudeLevels),
          (id: 'haiku', label: 'Claude Haiku 5.5', levels: _claudeLevels),
        ];

      case ProviderKind.codex:
        return _discoverCodexModels();

      case ProviderKind.antigravity:
        return _discoverAgyModels();

      case ProviderKind.openCode:
        return _discoverOpenCodeModels();

      case ProviderKind.lmStudio:
        return _discoverLmStudioModels();
    }
  }

  Future<List<DiscoveredModel>> _discoverCodexModels() async {
    final home = Platform.environment['HOME'] ?? '';
    final cacheFile = File('$home/.codex/models_cache.json');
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

  Future<List<DiscoveredModel>> _discoverAgyModels() async {
    final home = Platform.environment['HOME'] ?? '';
    final agyBin = File('$home/.local/bin/agy').existsSync()
        ? '$home/.local/bin/agy'
        : 'agy';
    try {
      final res = await Process.run(agyBin, ['models'], runInShell: false);
      if (res.exitCode == 0) {
        final byBaseId = <String, ({String label, List<String> levels})>{};
        for (final line in (res.stdout as String).split('\n')) {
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
    try {
      final res = await Process.run('opencode', [
        'models',
      ], runInShell: false).timeout(const Duration(seconds: 20));
      if (res.exitCode != 0) return const [];
      return [
        for (final line in (res.stdout as String).split('\n'))
          if (line.trim().contains('/')) line.trim(),
      ];
    } catch (_) {
      return const [];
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
    final home = Platform.environment['HOME'] ?? '';
    final lmsBin = File('$home/.lmstudio/bin/lms').existsSync()
        ? '$home/.lmstudio/bin/lms'
        : 'lms';
    try {
      final res = await Process.run(lmsBin, [
        'ls',
        '--json',
      ], runInShell: false);
      if (res.exitCode == 0) {
        final decoded = jsonDecode(res.stdout as String);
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
