@TestOn('mac-os || linux')
library;

import 'dart:io';

import 'package:codefusion_host/src/model_discovery_service.dart';
import 'package:test/test.dart';

/// `opencode models` runs a real child process (a shell script here).
void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('cf-discovery-'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<String> script(String body) async {
    final f = File('${dir.path}/opencode')
      ..writeAsStringSync('#!/bin/sh\n$body');
    await Process.run('chmod', ['+x', f.path], runInShell: false);
    return f.path;
  }

  test('opencode models never sees paid API keys', () async {
    final exe = await script(
      '/usr/bin/env > "${dir.path}/env.txt"\necho "lmstudio/gemma"',
    );
    final ids = await ModelDiscoveryService(
      openCodeExecutable: exe,
      environment: {
        'PATH': '/usr/bin:/bin',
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
    final pidFile = File('${dir.path}/pid');
    final exe = await script('echo \$\$ > "${pidFile.path}"\nexec sleep 30');
    final watch = Stopwatch()..start();
    final ids = await ModelDiscoveryService(
      openCodeExecutable: exe,
      environment: {'PATH': '/usr/bin:/bin'},
      timeout: const Duration(milliseconds: 500),
    ).openCodeModelIds();
    expect(ids, isEmpty);
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
    final pid = int.parse(pidFile.readAsStringSync().trim());
    var alive = true;
    for (var i = 0; i < 50 && alive; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final res = await Process.run('kill', ['-0', '$pid'], runInShell: false);
      alive = res.exitCode == 0;
    }
    expect(alive, isFalse, reason: 'the hung process is still running');
  });
}
