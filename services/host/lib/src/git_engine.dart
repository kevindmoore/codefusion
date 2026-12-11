import 'dart:io';

import 'package:codefusion_host/src/unified_diff_parser.dart' as diff_parser;
import 'package:core/core.dart';

class GitEngine {
  /// Runs git in [dir]. Another git program (an editor, GitHub Desktop,
  /// GitKraken) briefly holds `.git/index.lock` while it refreshes, and a
  /// command that needs the index then fails at once without changing
  /// anything; it is tried again for up to [lockWait]. A lock still there
  /// after that is reported with what to do about it.
  Future<ProcessResult> _git(String dir, List<String> args) async {
    final deadline = DateTime.now().add(lockWait);
    while (true) {
      final res = await Process.run(
        'git',
        args,
        workingDirectory: dir,
        runInShell: false,
      );
      if (res.exitCode == 0 || !isIndexLocked('${res.stderr}')) return res;
      if (DateTime.now().isAfter(deadline)) {
        return ProcessResult(
          res.pid,
          res.exitCode,
          res.stdout,
          '${res.stderr}\n$indexLockedHint',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
  }

  /// How long [_git] waits for another program's index lock.
  static const lockWait = Duration(seconds: 3);

  static const indexLockedHint =
      'Another git program is using this repository. Try again in a '
      'moment. If it keeps failing, no git command is running, and the '
      'other programs are closed, delete .git/index.lock (a git program '
      'that crashed left it behind).';

  /// Whether git's [stderr] says another process holds the index lock.
  static bool isIndexLocked(String stderr) =>
      stderr.contains('index.lock') && stderr.contains('File exists');

  static const _emptyTreeSha = '4b825dc642cb6eb9a060e54bf8d69288fbee4904';

  Future<GitBaseline> captureBaseline({
    required String assignmentId,
    required String repositoryDir,
    required String executionDir,
    String? worktreePath,
  }) async {
    final shaRes = await _git(executionDir, ['rev-parse', 'HEAD']);
    if (shaRes.exitCode != 0) {
      final insideRes = await _git(executionDir, [
        'rev-parse',
        '--is-inside-work-tree',
      ]);
      if (insideRes.exitCode != 0 ||
          (insideRes.stdout as String).trim() != 'true') {
        throw StateError('git rev-parse HEAD failed: ${shaRes.stderr}');
      }
      final symRes = await _git(executionDir, [
        'symbolic-ref',
        '--short',
        'HEAD',
      ]);
      final branch = symRes.exitCode == 0
          ? (symRes.stdout as String).trim()
          : 'main';
      return GitBaseline(
        assignmentId: assignmentId,
        repositoryDir: repositoryDir,
        executionDir: executionDir,
        branch: branch.isEmpty ? 'main' : branch,
        baseSha: _emptyTreeSha,
        worktreePath: worktreePath,
        capturedAt: DateTime.now().toUtc(),
      );
    }
    final branchRes = await _git(executionDir, [
      'rev-parse',
      '--abbrev-ref',
      'HEAD',
    ]);
    final currentBranch = (branchRes.stdout as String).trim();
    var baseSha = (shaRes.stdout as String).trim();

    // If this directory is a linked worktree (or non-main branch), compare against
    // the merge-base with the main worktree / main branch so committed worktree
    // changes are immediately visible in Review Changes.
    final worktrees = await listWorktrees(executionDir);
    final mainWorktree = worktrees.isNotEmpty ? worktrees.first : null;
    final mainBranch = mainWorktree?.branch;
    final targetRef = (mainBranch != null && mainBranch != currentBranch)
        ? mainBranch
        : (currentBranch != 'main' && currentBranch != 'master'
              ? 'main'
              : null);

    if (targetRef != null) {
      final mergeBase = await _git(executionDir, [
        'merge-base',
        'HEAD',
        targetRef,
      ]);
      if (mergeBase.exitCode == 0) {
        final candidate = (mergeBase.stdout as String).trim();
        if (candidate.isNotEmpty) {
          baseSha = candidate;
        }
      } else if (mainWorktree != null && mainWorktree.headSha.isNotEmpty) {
        final fallbackBase = await _git(executionDir, [
          'merge-base',
          'HEAD',
          mainWorktree.headSha,
        ]);
        if (fallbackBase.exitCode == 0 &&
            (fallbackBase.stdout as String).trim().isNotEmpty) {
          baseSha = (fallbackBase.stdout as String).trim();
        }
      }
    }

    return GitBaseline(
      assignmentId: assignmentId,
      repositoryDir: mainWorktree?.path ?? repositoryDir,
      executionDir: executionDir,
      branch: currentBranch,
      baseSha: baseSha,
      worktreePath:
          worktreePath ??
          (mainWorktree != null && mainWorktree.path != executionDir
              ? executionDir
              : null),
      capturedAt: DateTime.now().toUtc(),
    );
  }

  Future<List<GitWorktreeInfo>> listWorktrees(String repoDir) async {
    final res = await _git(repoDir, ['worktree', 'list', '--porcelain']);
    if (res.exitCode != 0) {
      throw StateError('git worktree list failed: ${res.stderr}');
    }
    final blocks = (res.stdout as String).trim().split('\n\n');
    final out = <GitWorktreeInfo>[];
    for (var i = 0; i < blocks.length; i++) {
      String? path;
      String? head;
      String? branch;
      for (final line in blocks[i].split('\n')) {
        if (line.startsWith('worktree ')) path = line.substring(9).trim();
        if (line.startsWith('HEAD ')) head = line.substring(5).trim();
        if (line.startsWith('branch ')) {
          branch = line.substring(7).replaceFirst('refs/heads/', '').trim();
        }
      }
      if (path != null && head != null) {
        out.add(
          GitWorktreeInfo(
            path: path,
            headSha: head,
            branch: branch,
            isMain: i == 0,
          ),
        );
      }
    }
    return out;
  }

  List<String> _diffScopeArgs(String baseSha, String? mode) => switch (mode) {
    'staged' => const ['--cached'],
    'unstaged' => const <String>[],
    _ => [baseSha],
  };

  Future<List<GitChangedFile>> getChangedFiles(
    String executionDir,
    String baseSha, {
    String? mode,
  }) async {
    final scope = _diffScopeArgs(baseSha, mode);
    // --no-renames: with rename detection numstat prints `a/{x => y}` while
    // name-status prints two columns, so paths would not match each other or
    // the working tree. A rename is listed as a delete plus an add instead.
    final numstat = await _git(executionDir, [
      'diff',
      '--numstat',
      '--no-renames',
      ...scope,
    ]);
    final status = await _git(executionDir, [
      'diff',
      '--name-status',
      '--no-renames',
      ...scope,
    ]);
    if (numstat.exitCode != 0 || status.exitCode != 0) {
      throw StateError('git diff failed: ${numstat.stderr} ${status.stderr}');
    }
    final statusMap = <String, String>{};
    for (final line in (status.stdout as String).split('\n')) {
      if (line.trim().isEmpty) continue;
      final parts = line.split('\t');
      if (parts.length >= 2) {
        statusMap[parts.last.trim()] = parts.first.trim().substring(0, 1);
      }
    }
    final files = <GitChangedFile>[];
    for (final line in (numstat.stdout as String).split('\n')) {
      if (line.trim().isEmpty) continue;
      final parts = line.split('\t');
      if (parts.length >= 3) {
        final path = parts[2].trim();
        files.add(
          GitChangedFile(
            path: path,
            status: statusMap[path] ?? 'M',
            additions: int.tryParse(parts[0]) ?? 0,
            deletions: int.tryParse(parts[1]) ?? 0,
          ),
        );
      }
    }

    // Include untracked files so newly created files appear immediately in Review Changes.
    final untrackedRes = mode == 'staged'
        ? null
        : await _git(executionDir, [
            'ls-files',
            '--others',
            '--exclude-standard',
          ]);
    if (untrackedRes != null && untrackedRes.exitCode == 0) {
      for (final line in (untrackedRes.stdout as String).split('\n')) {
        final path = line.trim();
        if (path.isEmpty || statusMap.containsKey(path)) continue;
        final file = File('$executionDir/$path');
        var lineCount = 0;
        if (file.existsSync()) {
          try {
            lineCount = file.readAsLinesSync().length;
          } catch (_) {
            // Binary or non-UTF8 untracked files should still appear in the list.
            lineCount = 0;
          }
        }
        files.add(
          GitChangedFile(
            path: path,
            status: '?',
            additions: lineCount,
            deletions: 0,
          ),
        );
      }
    }
    return files;
  }

  /// Identifies one state of a changed file, to tell whether a turn touched
  /// it. Line counts alone miss edits to a file that was already dirty when
  /// the counts come out the same, so the file's size and mtime are included.
  static String changeFingerprint(String executionDir, GitChangedFile file) {
    final stat = FileStat.statSync('$executionDir/${file.path}');
    return '${file.status}:${file.additions}:${file.deletions}:'
        '${stat.size}:${stat.modified.microsecondsSinceEpoch}';
  }

  Future<List<Map<String, String>>> getRecentCommits(
    String executionDir, {
    int limit = 25,
  }) async {
    final res = await _git(executionDir, [
      'log',
      '-n',
      '$limit',
      '--pretty=format:%h\t%an\t%ar\t%s',
    ]);
    if (res.exitCode != 0) return const [];
    final out = <Map<String, String>>[];
    for (final line in (res.stdout as String).split('\n')) {
      final parts = line.split('\t');
      if (parts.length >= 4) {
        out.add({
          'sha': parts[0],
          'author': parts[1],
          'date': parts[2],
          'message': parts.sublist(3).join('\t'),
        });
      }
    }
    return out;
  }

  Future<GitWorktreeInfo> createWorktree({
    required String repoDir,
    required String branchName,
    required String targetPath,
  }) async {
    final res = await _git(repoDir, [
      'worktree',
      'add',
      '-b',
      branchName,
      targetPath,
    ]);
    if (res.exitCode != 0) {
      throw StateError('git worktree add failed: ${res.stderr}');
    }
    final list = await listWorktrees(repoDir);
    return list.firstWhere(
      (w) => w.path == targetPath || w.branch == branchName,
      orElse: () =>
          GitWorktreeInfo(path: targetPath, headSha: '', branch: branchName),
    );
  }

  /// The local branches, most recently committed first. [dir] is the
  /// worktree asked about: its branch is the current one.
  Future<List<GitBranchInfo>> listBranches(String dir) async {
    final res = await _git(dir, [
      'for-each-ref',
      '--sort=-committerdate',
      '--format=%(refname:short)%00%(HEAD)%00%(worktreepath)%00'
          '%(committerdate:relative)',
      'refs/heads',
    ]);
    if (res.exitCode != 0) {
      throw StateError('git for-each-ref failed: ${res.stderr}');
    }
    return [
      for (final line in (res.stdout as String).split('\n'))
        if (line.split('\x00') case [
          final name,
          final head,
          final worktree,
          final date,
        ])
          GitBranchInfo(
            name: name,
            isCurrent: head == '*',
            worktreePath: worktree.isEmpty ? null : worktree,
            lastCommit: date,
          ),
    ];
  }

  /// Makes [name] from [dir]'s current commit and switches [dir] to it.
  /// Uncommitted changes come along to the new branch.
  Future<void> createBranch(String dir, String name) async {
    final res = await _git(dir, ['switch', '-c', name]);
    if (res.exitCode != 0) {
      throw StateError(_gitError('Could not create $name', res));
    }
  }

  /// Switches [dir] to the existing branch [name]. Git refuses, leaving
  /// everything as it was, when uncommitted changes would be overwritten
  /// or another worktree has the branch.
  Future<void> switchBranch(String dir, String name) async {
    final res = await _git(dir, ['switch', name]);
    if (res.exitCode != 0) {
      throw StateError(_gitError('Could not switch to $name', res));
    }
  }

  static String _gitError(String what, ProcessResult res) {
    final err = (res.stderr as String).trim();
    final out = (res.stdout as String).trim();
    final detail = err.isNotEmpty ? err : out;
    return detail.isEmpty ? what : '$what: $detail';
  }

  Future<void> removeWorktree({
    required String repoDir,
    required String worktreePath,
  }) async {
    final res = await _git(repoDir, ['worktree', 'remove', worktreePath]);
    if (res.exitCode != 0) {
      throw StateError('git worktree remove failed: ${res.stderr}');
    }
  }

  Future<List<DiffHunk>> getFileDiff(
    String executionDir,
    String baseSha,
    String filePath, {
    String? mode,
  }) async {
    final res = await _git(executionDir, [
      'diff',
      '-U3',
      '--no-renames',
      ..._diffScopeArgs(baseSha, mode),
      '--',
      filePath,
    ]);
    if (res.exitCode != 0) {
      throw StateError('git diff file failed: ${res.stderr}');
    }
    final raw = res.stdout as String;
    if (raw.trim().isNotEmpty) {
      return parseUnifiedDiff(raw);
    }

    // Fallback for untracked files: diff against /dev/null.
    final untrackedFile = File('$executionDir/$filePath');
    if (untrackedFile.existsSync()) {
      final noIndex = await _git(executionDir, [
        'diff',
        '--no-index',
        '--',
        '/dev/null',
        filePath,
      ]);
      if ((noIndex.stdout as String).trim().isNotEmpty) {
        return parseUnifiedDiff(noIndex.stdout as String);
      }
    }
    return const [];
  }

  static List<DiffHunk> parseUnifiedDiff(String rawDiff) =>
      diff_parser.parseUnifiedDiff(rawDiff);

  Future<void> stageFiles(String dir, List<String> paths) async {
    if (paths.isEmpty) return _add(dir, const ['-A']);
    // git refuses the whole `add` when any path is gone from both the disk
    // and the index (a deletion already staged), so one such path in a
    // folder kept the rest from staging. Those have nothing left to stage.
    final known = await _git(dir, [
      'ls-files',
      '--cached',
      '--others',
      '--exclude-standard',
      '-z',
      '--',
      ...paths,
    ]);
    if (known.exitCode != 0) {
      throw StateError('git ls-files failed: ${known.stderr}');
    }
    final listed = (known.stdout as String).split('\x00');
    final stageable = [
      for (final p in paths)
        if (listed.any((l) => l == p || l.startsWith('$p/')) ||
            FileSystemEntity.typeSync('$dir/$p') !=
                FileSystemEntityType.notFound)
          p,
    ];
    if (stageable.isEmpty) return;
    await _add(dir, ['--', ...stageable]);
  }

  Future<void> _add(String dir, List<String> rest) async {
    final res = await _git(dir, ['add', ...rest]);
    if (res.exitCode != 0) {
      throw StateError('git add failed: ${res.stderr}');
    }
  }

  Future<void> unstageFiles(String dir, List<String> paths) async {
    final hasHead =
        (await _git(dir, ['rev-parse', '--verify', 'HEAD'])).exitCode == 0;
    final args = hasHead
        ? (paths.isEmpty
              ? ['reset', 'HEAD']
              : ['reset', 'HEAD', '--', ...paths])
        : (paths.isEmpty
              ? ['rm', '--cached', '-r', '.']
              : ['rm', '--cached', '-r', '--', ...paths]);
    final res = await _git(dir, args);
    if (res.exitCode != 0) {
      throw StateError('git unstage failed: ${res.stderr}');
    }
  }

  Future<List<String>> listStagedPaths(String dir) async {
    // --no-renames, as in getChangedFiles: a staged rename's old path is a
    // staged deletion. With rename detection only the new path came back,
    // so the old one stayed in the change list with a Stage button that
    // could do nothing.
    final res = await _git(dir, [
      'diff',
      '--cached',
      '--name-only',
      '--no-renames',
    ]);
    if (res.exitCode != 0) return const [];
    return (res.stdout as String)
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
  }

  Future<void> stageHunk(String dir, String filePath, DiffHunk hunk) async {
    final tracked =
        (await _git(dir, [
          'ls-files',
          '--error-unmatch',
          '--',
          filePath,
        ])).exitCode ==
        0;
    if (!tracked) {
      await stageFiles(dir, [filePath]);
      return;
    }
    final buf = StringBuffer()
      ..writeln('--- a/$filePath')
      ..writeln('+++ b/$filePath')
      ..writeln(hunk.header);
    for (final line in hunk.lines) {
      final prefix = switch (line.kind) {
        DiffLineKind.add => '+',
        DiffLineKind.delete => '-',
        DiffLineKind.context => ' ',
      };
      buf.writeln('$prefix${line.content}');
    }
    final proc = await Process.start(
      'git',
      ['apply', '--cached', '--unidiff-zero', '-'],
      workingDirectory: dir,
      runInShell: false,
    );
    proc.stdin.write(buf.toString());
    await proc.stdin.close();
    final err = await proc.stderr
        .transform(const SystemEncoding().decoder)
        .join();
    final code = await proc.exitCode;
    if (code != 0) {
      throw StateError('git apply --cached failed: $err');
    }
  }

  Future<String> commit(String dir, String message) async {
    final res = await _git(dir, ['commit', '-m', message]);
    if (res.exitCode != 0) {
      throw StateError('git commit failed: ${res.stderr}');
    }
    final sha = await _git(dir, ['rev-parse', '--short', 'HEAD']);
    return (sha.stdout as String).trim();
  }

  Future<String> push(String dir) async {
    var args = const ['push'];
    final upstream = await _git(dir, ['rev-parse', '--abbrev-ref', '@{u}']);
    if (upstream.exitCode != 0) {
      final branchRes = await _git(dir, ['symbolic-ref', '--short', 'HEAD']);
      final branch = branchRes.exitCode == 0
          ? (branchRes.stdout as String).trim()
          : '';
      final remotes = ((await _git(dir, ['remote'])).stdout as String)
          .split('\n')
          .map((r) => r.trim())
          .where((r) => r.isNotEmpty)
          .toList();
      if (branch.isNotEmpty && remotes.isNotEmpty) {
        final remote = remotes.contains('origin') ? 'origin' : remotes.first;
        args = ['push', '-u', remote, branch];
      }
    }
    final res = await _git(dir, args);
    final out = (res.stdout as String).trim();
    final err = (res.stderr as String).trim();
    if (res.exitCode != 0) {
      final message = err.isNotEmpty ? err : out;
      throw StateError(
        'git push failed: $message'
        '${isSignInFailure(message) ? '\n$signInHint' : ''}',
      );
    }
    return out.isNotEmpty ? out : err;
  }

  /// Whether git's [message] means the remote refused who it was signed in
  /// as, or git had no sign-in to offer.
  static bool isSignInFailure(String message) {
    final m = message.toLowerCase();
    return m.contains('invalid username or token') ||
        m.contains('authentication failed') ||
        m.contains('could not read username') ||
        m.contains('could not read password');
  }

  /// The Host runs git without a terminal, so git can't ask for a sign-in.
  static const signInHint =
      'Git has no working sign-in for this remote. Push once from a '
      'terminal (git push) and sign in when asked; git saves the sign-in, '
      'and pushing from here works after that.';
}
