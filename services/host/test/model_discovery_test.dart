import 'dart:io';

import 'package:codefusion_host/src/model_discovery_service.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

import 'support/fake_tool.dart';

/// `opencode models` runs a real child process (a script here; on Windows
/// a `.cmd`, like npm's).
void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('cf-discovery-'));
  tearDown(() => dir.deleteSync(recursive: true));

  // Just enough environment for the fake tool to run.
  final baseEnv = Platform.isWindows
      ? {
          'PATH': Platform.environment['PATH'] ?? '',
          'SystemRoot': Platform.environment['SystemRoot'] ?? r'C:\Windows',
        }
      : {'PATH': '/usr/bin:/bin'};

  bool alive(int pid) {
    final res = Platform.isWindows
        ? Process.runSync('tasklist', ['/FI', 'PID eq $pid', '/NH'])
        : Process.runSync('kill', ['-0', '$pid']);
    return Platform.isWindows
        ? (res.stdout as String).contains(' $pid ')
        : res.exitCode == 0;
  }

  group('Claude models', () {
    test('come from Claude Code, so a new version needs no app '
        'update', () async {
      final models = await ModelDiscoveryService(
        claudeModels: () async => [
          (id: 'opus', label: 'Claude Opus 5.6', levels: ['high']),
        ],
      ).discoverModels(ProviderKind.claudeCode);
      expect(models.single.label, 'Claude Opus 5.6');
    });

    test('fall back to unversioned names when Claude Code gives none or '
        'fails', () async {
      for (final ask in <Future<List<DiscoveredModel>> Function()>[
        () async => [],
        () async => throw const ProcessException('claude', []),
      ]) {
        final models = await ModelDiscoveryService(claudeModels: ask)
            .discoverModels(ProviderKind.claudeCode);
        expect(models, ModelDiscoveryService.claudeFallback);
        expect(models.first.id, 'opus');
        expect(models.map((m) => m.label), everyElement(isNot(contains('.'))));
      }
    });
  });

  test('opencode models never sees paid API keys', () async {
    final envFile = '${dir.path}/env.txt';
    final exe = FakeTool.write(
      dir,
      'opencode',
      sh: '/usr/bin/env > "$envFile"\necho "lmstudio/gemma"',
      cmd: 'set > "$envFile"\necho lmstudio/gemma',
    );
    final ids = await ModelDiscoveryService(
      openCodeExecutable: exe,
      environment: {
        ...baseEnv,
        'KEEP_ME': 'yes',
        'OPENROUTER_API_KEY': 'or',
        'ANTHROPIC_AUTH_TOKEN': 'tok',
        'CLAUDE_CODE_USE_BEDROCK': '1',
      },
    ).openCodeModelIds();
    expect(ids, ['lmstudio/gemma']);
    final env = File('${dir.path}/env.txt').readAsStringSync();
    expect(env, contains('KEEP_ME=yes'));
    for (final key in [
      'OPENROUTER_API_KEY',
      'ANTHROPIC_AUTH_TOKEN',
      'CLAUDE_CODE_USE_BEDROCK',
    ]) {
      expect(env, isNot(contains('$key=')), reason: key);
    }
  });

  test('a hung opencode is killed when discovery gives up', () async {
    // A program under the wrapper script, like node under npm's opencode.cmd:
    // ending only the wrapper would leave it running.
    final pidFile = File('${dir.path}/pid');
    File('${dir.path}/hang.dart').writeAsStringSync('''
import 'dart:io';
void main() async {
  File(r'${pidFile.path}').writeAsStringSync('\$pid');
  await Future<void>.delayed(const Duration(seconds: 30));
}
''');
    final exe = FakeTool.dart(dir, 'opencode', '${dir.path}/hang.dart');
    final watch = Stopwatch()..start();
    final ids = await ModelDiscoveryService(
      openCodeExecutable: exe,
      environment: {...Platform.environment},
      timeout: const Duration(seconds: 3),
    ).openCodeModelIds();
    expect(ids, isEmpty);
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
    final pid = int.parse(pidFile.readAsStringSync().trim());
    var running = true;
    for (var i = 0; i < 50 && running; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      running = alive(pid);
    }
    expect(running, isFalse, reason: 'the hung process is still running');
  });
}
