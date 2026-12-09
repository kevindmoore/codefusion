@TestOn('mac-os')
library;

import 'dart:io';

import 'package:test/test.dart';

/// Runs `fingerprint()` from scripts/embed_host.sh (the real function text)
/// with ROOT_DIR=[root].
Future<String> _fingerprint(String script, String root) async {
  final fn = RegExp(
    r'^fingerprint\(\) \{\n[\s\S]*?\n\}\n',
    multiLine: true,
  ).firstMatch(script)!.group(0)!;
  final result = await Process.run('/bin/zsh', [
    '-c',
    'set -euo pipefail\n'
        'ROOT_DIR="\$1"\n'
        'HOST_DIR="\$ROOT_DIR/services/host"\n'
        'clean_env=(env)\n'
        'DART=/usr/bin/true\n'
        '$fn\n'
        'fingerprint',
    'zsh',
    root,
  ], runInShell: false);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  return '${result.stdout}'.trim();
}

void main() {
  test(
    'the Host fingerprint ignores parent folders named build or test',
    () async {
      final repo = Directory.current.parent.parent.path;
      final script = File('$repo/scripts/embed_host.sh').readAsStringSync();
      final tmp = await Directory.systemTemp.createTemp('cf_fp');
      addTearDown(() => tmp.delete(recursive: true));
      // The same checkout, seen from under .../build/test/.
      final nested = Directory('${tmp.path}/build/test')
        ..createSync(recursive: true);
      final link = Link('${nested.path}/codefusion')..createSync(repo);

      final direct = await _fingerprint(script, repo);
      final viaBuild = await _fingerprint(script, link.path);
      expect(direct, matches(RegExp(r'^[0-9a-f]{40}$')));
      expect(
        viaBuild,
        direct,
        reason: 'a checkout under build/ or test/ must hash the same sources',
      );
    },
  );
}
