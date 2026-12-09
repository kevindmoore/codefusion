import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/git_image_reader.dart';
import 'package:test/test.dart';

Future<String> _git(String dir, List<String> args) async {
  final res = await Process.run('git', args, workingDirectory: dir);
  if (res.exitCode != 0) {
    throw StateError('git ${args.join(' ')} failed: ${res.stderr}');
  }
  return (res.stdout as String).trim();
}

/// Bytes that aren't valid UTF-8, like a real PNG's.
List<int> _png(int marker) => [
  0x89,
  0x50,
  0x4e,
  0x47,
  0x0d,
  0x0a,
  0xff,
  marker,
];

void main() {
  late Directory repo;
  late String baseSha;
  const reader = GitImageReader();

  List<int>? side(Map<String, Object?> r, String key) =>
      r[key] == null ? null : base64Decode(r[key]! as String);

  setUp(() async {
    repo = await Directory.systemTemp.createTemp('cf_git_image_');
    await _git(repo.path, ['init', '-b', 'main']);
    await _git(repo.path, ['config', 'user.email', 't@example.com']);
    await _git(repo.path, ['config', 'user.name', 'T']);
    File('${repo.path}/logo.png').writeAsBytesSync(_png(1));
    await _git(repo.path, ['add', '.']);
    await _git(repo.path, ['commit', '-m', 'init']);
    baseSha = await _git(repo.path, ['rev-parse', 'HEAD']);
  });

  tearDown(() => repo.delete(recursive: true));

  test(
    'a changed image: before is the baseline, after the working file',
    () async {
      File('${repo.path}/logo.png').writeAsBytesSync(_png(2));
      final r = await reader.read(
        executionDir: repo.path,
        baseSha: baseSha,
        relativePath: 'logo.png',
      );
      expect(side(r, 'before'), _png(1));
      expect(side(r, 'after'), _png(2));
      expect(r['tooLarge'], isFalse);
    },
  );

  test('staged: before is HEAD, after is the staged copy', () async {
    File('${repo.path}/logo.png').writeAsBytesSync(_png(2));
    await _git(repo.path, ['add', 'logo.png']);
    File('${repo.path}/logo.png').writeAsBytesSync(_png(3));
    final r = await reader.read(
      executionDir: repo.path,
      baseSha: baseSha,
      relativePath: 'logo.png',
      mode: 'staged',
    );
    expect(side(r, 'before'), _png(1));
    expect(side(r, 'after'), _png(2));
  });

  test('a new image has no before; a deleted one has no after', () async {
    File('${repo.path}/new.png').writeAsBytesSync(_png(9));
    final added = await reader.read(
      executionDir: repo.path,
      baseSha: baseSha,
      relativePath: 'new.png',
    );
    expect(side(added, 'before'), isNull);
    expect(side(added, 'after'), _png(9));

    File('${repo.path}/logo.png').deleteSync();
    final deleted = await reader.read(
      executionDir: repo.path,
      baseSha: baseSha,
      relativePath: 'logo.png',
    );
    expect(side(deleted, 'before'), _png(1));
    expect(side(deleted, 'after'), isNull);
  });
}
