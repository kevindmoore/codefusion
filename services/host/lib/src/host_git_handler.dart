import 'dart:io';

import 'package:codefusion_host/src/commit_message_writer.dart';
import 'package:codefusion_host/src/file_text_editor.dart';
import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/git_image_reader.dart';
import 'package:codefusion_host/src/host_path_policy.dart';
import 'package:codefusion_host/src/project_file_finder.dart';
import 'package:core/core.dart';
import 'package:path/path.dart' as p;

class HostGitHandler {
  HostGitHandler({
    required this.gitEngine,
    required this.pathPolicy,
    this.commitMessages,
  });

  static const methods = {
    HostMethods.projectWorktrees,
    HostMethods.gitCaptureBaseline,
    HostMethods.gitGetChanges,
    HostMethods.gitGetFileDiff,
    HostMethods.gitFileImages,
    HostMethods.gitLog,
    HostMethods.gitCreateWorktree,
    HostMethods.gitRemoveWorktree,
    HostMethods.gitBranches,
    HostMethods.gitCreateBranch,
    HostMethods.gitSwitchBranch,
    HostMethods.gitStage,
    HostMethods.gitUnstage,
    HostMethods.gitStageHunk,
    HostMethods.gitStagedFiles,
    HostMethods.gitSuggestCommitMessage,
    HostMethods.gitCommit,
    HostMethods.gitPush,
    HostMethods.fsList,
    HostMethods.fsRead,
    HostMethods.fsFind,
    HostMethods.fsReadText,
    HostMethods.fsWriteText,
  };

  final GitEngine gitEngine;
  final HostPathPolicy pathPolicy;

  /// Writes suggested commit messages; the Claude CLI by default.
  final CommitMessageWriter? commitMessages;

  /// Every directory a client names must be inside a registered project.
  Future<String> _dir(Map<String, Object?> payload, String key) =>
      pathPolicy.requireAllowed(payload[key] as String);

  /// A repository-relative path that must stay inside [dir].
  String _file(String dir, Map<String, Object?> payload) =>
      HostPathPolicy.requireInside(dir, payload['filePath'] as String);

  String _rev(Map<String, Object?> payload, String key) =>
      HostPathPolicy.requireRevision(payload[key] as String, key);

  List<String> _paths(String dir, Map<String, Object?> payload) => [
    for (final path
        in ((payload['paths'] as List?) ?? const []).whereType<String>())
      p.relative(HostPathPolicy.requireInside(dir, path), from: dir),
  ];

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.projectWorktrees:
        final worktrees = await gitEngine.listWorktrees(
          await _dir(payload, 'rootPath'),
        );
        return {'worktrees': worktrees.map((w) => w.toJson()).toList()};

      case HostMethods.gitCaptureBaseline:
        final worktreePath = payload['worktreePath'] as String?;
        final baseline = await gitEngine.captureBaseline(
          assignmentId: payload['assignmentId'] as String,
          repositoryDir: await _dir(payload, 'repositoryDir'),
          executionDir: await _dir(payload, 'executionDir'),
          worktreePath: worktreePath == null
              ? null
              : await pathPolicy.requireAllowed(worktreePath),
        );
        return {'baseline': baseline.toJson()};

      case HostMethods.gitGetChanges:
        final files = await gitEngine.getChangedFiles(
          await _dir(payload, 'executionDir'),
          _rev(payload, 'baseSha'),
          mode: payload['mode'] as String?,
        );
        return {'files': files.map((f) => f.toJson()).toList()};

      case HostMethods.gitGetFileDiff:
        final dir = await _dir(payload, 'executionDir');
        final hunks = await gitEngine.getFileDiff(
          dir,
          _rev(payload, 'baseSha'),
          p.relative(_file(dir, payload), from: dir),
          mode: payload['mode'] as String?,
        );
        return {'hunks': hunks.map((h) => h.toJson()).toList()};

      case HostMethods.gitFileImages:
        final dir = await _dir(payload, 'executionDir');
        return const GitImageReader().read(
          executionDir: dir,
          baseSha: _rev(payload, 'baseSha'),
          relativePath: p.relative(_file(dir, payload), from: dir),
          mode: payload['mode'] as String?,
        );

      case HostMethods.gitLog:
        final commits = await gitEngine.getRecentCommits(
          await _dir(payload, 'executionDir'),
          limit: ((payload['limit'] as int?) ?? 25).clamp(1, 500),
        );
        return {'commits': commits};

      case HostMethods.gitCreateWorktree:
        final repoDir = await _dir(payload, 'repoDir');
        final wt = await gitEngine.createWorktree(
          repoDir: repoDir,
          branchName: _rev(payload, 'branchName'),
          targetPath: await _newWorktreePath(repoDir, payload),
        );
        return {'worktree': wt.toJson()};

      case HostMethods.gitRemoveWorktree:
        await gitEngine.removeWorktree(
          repoDir: await _dir(payload, 'repoDir'),
          worktreePath: await _dir(payload, 'worktreePath'),
        );
        return {'removed': true};

      case HostMethods.gitBranches:
        final branches = await gitEngine.listBranches(
          await _dir(payload, 'executionDir'),
        );
        return {'branches': branches.map((b) => b.toJson()).toList()};

      case HostMethods.gitCreateBranch:
        await gitEngine.createBranch(
          await _dir(payload, 'executionDir'),
          _rev(payload, 'branchName'),
        );
        return {'switched': true};

      case HostMethods.gitSwitchBranch:
        await gitEngine.switchBranch(
          await _dir(payload, 'executionDir'),
          _rev(payload, 'branchName'),
        );
        return {'switched': true};

      case HostMethods.gitStage:
        final dir = await _dir(payload, 'executionDir');
        await gitEngine.stageFiles(dir, _paths(dir, payload));
        return {'staged': true};

      case HostMethods.gitUnstage:
        final dir = await _dir(payload, 'executionDir');
        await gitEngine.unstageFiles(dir, _paths(dir, payload));
        return {'unstaged': true};

      case HostMethods.gitStageHunk:
        final dir = await _dir(payload, 'executionDir');
        await gitEngine.stageHunk(
          dir,
          p.relative(_file(dir, payload), from: dir),
          DiffHunk.fromJson((payload['hunk'] as Map).cast<String, Object?>()),
        );
        return {'staged': true};

      case HostMethods.gitStagedFiles:
        final paths = await gitEngine.listStagedPaths(
          await _dir(payload, 'executionDir'),
        );
        return {'paths': paths};

      case HostMethods.gitSuggestCommitMessage:
        final message = await (commitMessages ?? CommitMessageWriter()).write(
          await _dir(payload, 'executionDir'),
          notes: payload['notes'] as String? ?? '',
        );
        return {'message': message};

      case HostMethods.gitCommit:
        final sha = await gitEngine.commit(
          await _dir(payload, 'executionDir'),
          payload['message'] as String,
        );
        return {'sha': sha};

      case HostMethods.gitPush:
        final output = await gitEngine.push(
          await _dir(payload, 'executionDir'),
        );
        return {'output': output};

      case HostMethods.fsList:
        final dir = Directory(await _dir(payload, 'dirPath'));
        if (!dir.existsSync()) return {'entries': const <Object?>[]};
        final entries = <Map<String, Object?>>[];
        for (final entity in dir.listSync(followLinks: false)) {
          final name = p.basename(entity.path);
          if (FileNames.hiddenInBrowser(name)) continue;
          entries.add({
            'path': entity.path,
            'name': name,
            'isDir': entity is Directory,
          });
        }
        entries.sort((a, b) {
          final aDir = (a['isDir'] as bool) ? 0 : 1;
          final bDir = (b['isDir'] as bool) ? 0 : 1;
          if (aDir != bDir) return aDir.compareTo(bDir);
          return (a['path'] as String).compareTo(b['path'] as String);
        });
        return {'entries': entries};

      case HostMethods.fsRead:
        final file = File(
          await pathPolicy.requireAllowed(payload['filePath'] as String),
        );
        if (!file.existsSync()) return {'lines': const <String>[]};
        try {
          return {'lines': await file.readAsLines()};
        } catch (e) {
          return {
            'lines': ['Cannot read file: $e'],
          };
        }

      case HostMethods.fsFind:
        return {
          'paths': await ProjectFileFinder.find(
            await _dir(payload, 'dirPath'),
            payload['name'] as String,
          ),
        };

      case HostMethods.fsReadText:
        return FileTextEditor.read(
          await pathPolicy.requireAllowed(payload['filePath'] as String),
        );

      case HostMethods.fsWriteText:
        return FileTextEditor.write(
          await pathPolicy.requireAllowed(payload['filePath'] as String),
          payload['content'] as String,
          expectedModifiedMs: payload['expectedModifiedMs'] as int?,
          crlf: payload['crlf'] == true,
          force: payload['force'] == true,
        );

      default:
        throw UnsupportedError('Unknown git method: $method');
    }
  }

  /// A new worktree may go inside a registered root or beside the repository
  /// (the `<project>_wt` sibling convention), nowhere else.
  Future<String> _newWorktreePath(
    String repoDir,
    Map<String, Object?> payload,
  ) async {
    final raw = payload['targetPath'] as String;
    final parent = HostPathPolicy.canonicalize(
      p.dirname(HostPathPolicy.canonicalize(repoDir)),
    );
    try {
      final sibling = HostPathPolicy.requireInside(parent, raw);
      if (HostPathPolicy.canonicalize(p.dirname(sibling)) == parent) {
        return sibling;
      }
    } on StateError catch (_) {
      // Fall through to the registered-root check.
    }
    return pathPolicy.requireAllowed(raw, relativeTo: repoDir);
  }
}
