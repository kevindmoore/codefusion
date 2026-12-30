import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_path_policy.dart';
import 'package:path/path.dart' as p;

/// Finds the file a chat reply names. Replies often shorten a path to its
/// last part (`login_page.dart`, `auth/login_page.dart`), so when it isn't
/// at the project's top, any file whose path ends that way counts.
class ProjectFileFinder {
  const ProjectFileFinder._();

  static const maxMatches = 30;

  /// Absolute paths below [dir] that [name] can mean: one when it is exact,
  /// several when it is ambiguous, none when there is no such file. Ignored
  /// files are only found by their exact path.
  static Future<List<String>> find(String dir, String name) async {
    final wanted = p.posix.normalize(name.replaceAll(r'\', '/'));
    try {
      final exact = HostPathPolicy.requireInside(dir, wanted);
      if (FileSystemEntity.isFileSync(exact)) return [p.normalize(exact)];
    } on StateError {
      return const [];
    }
    if (p.isAbsolute(wanted)) return const [];
    final ProcessResult res;
    try {
      res = await Process.run(
        'git',
        ['ls-files', '--cached', '--others', '--exclude-standard', '-z'],
        workingDirectory: dir,
        runInShell: false,
        stdoutEncoding: const Utf8Codec(allowMalformed: true),
      );
    } on ProcessException {
      return const [];
    }
    if (res.exitCode != 0) return const [];
    return (res.stdout as String)
        .split('\x00')
        .toSet()
        .where((f) => f.endsWith('/$wanted'))
        .map((f) => p.normalize(p.join(dir, f)))
        .where(FileSystemEntity.isFileSync)
        .take(maxMatches)
        .toList();
  }
}
