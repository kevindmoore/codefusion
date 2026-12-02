import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';

class ModuleRegistry {
  ModuleRegistry() {
    register(_flutterModule);
    register(_customModule);
    register(_webRunnerModule);
  }

  final Map<String, DevelopmentModuleDefinition> _modules = {};

  void register(DevelopmentModuleDefinition module) {
    _modules[module.id] = module;
  }

  List<DevelopmentModuleDefinition> listModules() => _modules.values.toList();

  Future<List<TargetDeviceInfo>> listFlutterDevices() async {
    final res = await Process.run('flutter', [
      'devices',
      '--machine',
    ], runInShell: false);
    if (res.exitCode != 0) return const [];
    try {
      final list = jsonDecode(res.stdout as String) as List;
      return list
          .whereType<Map<String, Object?>>()
          .map(
            (d) => TargetDeviceInfo(
              id: d['id'] as String? ?? '',
              name: d['name'] as String? ?? 'Unknown',
              targetPlatform: d['targetPlatform'] as String? ?? '',
              isEmulator: d['emulator'] as bool? ?? false,
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static const _flutterModule = DevelopmentModuleDefinition(
    id: 'flutter',
    name: 'Flutter',
    description:
        'Run, hot-reload, hot-restart, analyze, and test Flutter apps.',
    supportedActions: [
      'run',
      'stop',
      'restart',
      'hotReload',
      'hotRestart',
      'analyze',
      'test',
    ],
    fields: [
      ModuleFieldSchema(
        key: 'targetDevice',
        label: 'Target Device ID',
        type: ModuleFieldType.text,
        defaultValue: 'macos',
      ),
      ModuleFieldSchema(
        key: 'entryPoint',
        label: 'Entry Point',
        type: ModuleFieldType.filePath,
        defaultValue: 'lib/main.dart',
      ),
      ModuleFieldSchema(
        key: 'mode',
        label: 'Build Mode',
        type: ModuleFieldType.select,
        defaultValue: 'debug',
        options: ['debug', 'profile', 'release'],
      ),
      ModuleFieldSchema(
        key: 'flavor',
        label: 'Flavor',
        type: ModuleFieldType.text,
      ),
      ModuleFieldSchema(
        key: 'dartDefines',
        label: 'Dart Defines',
        type: ModuleFieldType.argumentList,
      ),
    ],
  );

  static const _customModule = DevelopmentModuleDefinition(
    id: 'custom',
    name: 'Custom Process Runner',
    description:
        'Run any executable with explicit arguments and working directory.',
    supportedActions: ['run', 'stop', 'restart'],
    fields: [
      ModuleFieldSchema(
        key: 'executable',
        label: 'Executable',
        type: ModuleFieldType.text,
        required: true,
      ),
      ModuleFieldSchema(
        key: 'arguments',
        label: 'Arguments',
        type: ModuleFieldType.argumentList,
      ),
      ModuleFieldSchema(
        key: 'workingDirectory',
        label: 'Working Directory',
        type: ModuleFieldType.directoryPath,
      ),
    ],
  );

  static const _webRunnerModule = DevelopmentModuleDefinition(
    id: 'web',
    name: 'Web Dev Server',
    description: 'Generic web development server runner (e.g. Vite, Next, static server).',
    supportedActions: ['run', 'stop', 'restart'],
    fields: [
      ModuleFieldSchema(
        key: 'executable',
        label: 'Executable',
        type: ModuleFieldType.text,
        defaultValue: 'dart',
        required: true,
      ),
      ModuleFieldSchema(
        key: 'arguments',
        label: 'Arguments',
        type: ModuleFieldType.argumentList,
        defaultValue: 'pub global run dhttpd',
      ),
      ModuleFieldSchema(
        key: 'port',
        label: 'Port',
        type: ModuleFieldType.number,
        defaultValue: '8080',
      ),
    ],
  );
}
