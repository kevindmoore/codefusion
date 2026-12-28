import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// What a commit would contain, small enough to put in a prompt.
typedef CommitChanges = ({
  /// `git --name-status` style lines, one per file.
  String files,
  String diff,

  /// The latest commit subjects, newest first, to match their style.
  String recentSubjects,
});

/// Reads the changes the next commit would contain: the staged ones, or
/// everything uncommitted (new files too) when nothing is staged. Never
/// changes the repository.
class CommitChangesReader {
  const CommitChangesReader({this.maxDiffChars = 60000});

  /// Most diff characters returned, shared fairly between the files.
  final int maxDiffChars;

  static const _maxListedFiles = 300;
  static const _maxNewFiles = 200;
  static const _emptyTree = '4b825dc642cb6eb9a060e54bf8d69288fbee4904';

  /// Files that usually hold passwords or keys: named, never quoted.
  static final _secretFile = RegExp(
    r'^(\.env(\..*)?|.*\.env|.*\.(pem|key|p8|p12|pfx|jks|keystore)|id_[a-z0-9]+|'
    r'key\.properties|\.netrc|\.npmrc|.*(secret|credential).*'
    r'\.(json|ya?ml|toml|txt|properties|plist))$',
    caseSensitive: false,
  );

  static bool isSecretFile(String path) =>
      _secretFile.hasMatch(p.posix.basename(path));

  /// Null when there is nothing to commit.
  Future<CommitChanges?> read(String dir) async {
    final root = (await _git(dir, ['rev-parse', '--show-toplevel'])).trim();
    var scope = ['--cached'];
    var files = await _names(root, scope);
    final newFiles = <String>[];
    if (files.isEmpty) {
      scope = [await _hasHead(root) ? 'HEAD' : _emptyTree];
      files = await _names(root, scope);
      newFiles.addAll(
        (await _git(root, [
          'ls-files',
          '--others',
          '--exclude-standard',
          '-z',
        ])).split('\x00').where((f) => f.isNotEmpty),
      );
    }
    final names = [...files, for (final f in newFiles) 'A\t$f'];
    if (names.isEmpty) return null;

    final sections = [
      ..._sections(await _git(root, ['diff', ..._diffArgs, ...scope])),
      for (final f in newFiles.take(_maxNewFiles)) await _newFile(root, f),
    ];
    final hidden = names.length - _maxListedFiles;
    return (
      files: [
        ...names.take(_maxListedFiles),
        if (hidden > 0) '... and $hidden more files',
      ].join('\n'),
      diff: fit(sections, maxDiffChars).join('\n'),
      recentSubjects: await _hasHead(root)
          ? (await _git(root, ['log', '-8', '--format=%s'])).trim()
          : '',
    );
  }

  static const _diffArgs = ['--no-color', '--no-ext-diff', '--no-textconv'];

  Future<List<String>> _names(String root, List<String> scope) async =>
      const LineSplitter().convert(
        await _git(root, ['diff', '--name-status', ...scope]),
      );

  /// One section per file, with secret files' contents left out.
  static List<String> _sections(String diff) => [
    for (final s in diff.split(RegExp('^(?=diff --git )', multiLine: true)))
      if (s.trim().isNotEmpty) _withoutSecrets(s.trimRight()),
  ];

  static String _withoutSecrets(String section) {
    final header = section.split('\n').first;
    final path = header.split(' b/').last.replaceAll('"', '');
    return isSecretFile(path) ? '$header\n[contents left out]' : section;
  }

  Future<String> _newFile(String root, String path) async {
    final header = 'new file: $path';
    if (isSecretFile(path)) return '$header\n[contents left out]';
    final full = p.join(root, path);
    // A link is committed as a link; what it points to is not in the commit.
    if (FileSystemEntity.typeSync(full, followLinks: false) !=
        FileSystemEntityType.file) {
      return header;
    }
    try {
      final bytes = <int>[];
      await for (final part in File(full).openRead(0, 16000)) {
        bytes.addAll(part);
      }
      if (bytes.contains(0)) return '$header\n[binary file]';
      return '$header\n${utf8.decode(bytes, allowMalformed: true).trimRight()}';
    } on FileSystemException {
      return header;
    }
  }

  /// Cuts [sections] to about [budget] characters in all. Short ones stay
  /// whole and leave their unused share to the longer ones, so one huge
  /// file can't hide the rest.
  static List<String> fit(List<String> sections, int budget) {
    final result = [...sections];
    final bySize = [for (var i = 0; i < sections.length; i++) i]
      ..sort((a, b) => sections[a].length.compareTo(sections[b].length));
    var left = budget;
    for (var n = 0; n < bySize.length; n++) {
      final text = sections[bySize[n]];
      final share = left ~/ (bySize.length - n);
      if (text.length > share) {
        result[bySize[n]] = '${text.substring(0, share)}\n[cut]';
        left -= share;
      } else {
        left -= text.length;
      }
    }
    return result;
  }

  Future<bool> _hasHead(String root) async =>
      (await _run(root, ['rev-parse', '--verify', '-q', 'HEAD'])).exitCode == 0;

  Future<String> _git(String dir, List<String> args) async {
    final res = await _run(dir, args);
    if (res.exitCode != 0) {
      throw StateError('git ${args.first} failed: ${res.stderr}');
    }
    return res.stdout as String;
  }

  Future<ProcessResult> _run(String dir, List<String> args) => Process.run(
    'git',
    ['--no-optional-locks', '-c', 'core.quotepath=off', ...args],
    workingDirectory: dir,
    runInShell: false,
    stdoutEncoding: const Utf8Codec(allowMalformed: true),
    stderrEncoding: const Utf8Codec(allowMalformed: true),
  );
}
