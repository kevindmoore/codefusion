import 'package:codefusion_host/src/git_engine.dart';
import 'package:core/core.dart';

class HostGitHandler {
  HostGitHandler({required this.gitEngine});

  final GitEngine gitEngine;

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.projectWorktrees:
        final worktrees = await gitEngine.listWorktrees(
          payload['rootPath'] as String,
        );
        return {'worktrees': worktrees.map((w) => w.toJson()).toList()};

      case HostMethods.gitCaptureBaseline:
        final baseline = await gitEngine.captureBaseline(
          assignmentId: payload['assignmentId'] as String,
          repositoryDir: payload['repositoryDir'] as String,
          executionDir: payload['executionDir'] as String,
          worktreePath: payload['worktreePath'] as String?,
        );
        return {'baseline': baseline.toJson()};

      case HostMethods.gitGetChanges:
        final files = await gitEngine.getChangedFiles(
          payload['executionDir'] as String,
          payload['baseSha'] as String,
        );
        return {'files': files.map((f) => f.toJson()).toList()};

      case HostMethods.gitGetFileDiff:
        final hunks = await gitEngine.getFileDiff(
          payload['executionDir'] as String,
          payload['baseSha'] as String,
          payload['filePath'] as String,
        );
        return {'hunks': hunks.map((h) => h.toJson()).toList()};

      case HostMethods.gitLog:
        final commits = await gitEngine.getRecentCommits(
          payload['executionDir'] as String,
          limit: (payload['limit'] as int?) ?? 25,
        );
        return {'commits': commits};

      case HostMethods.gitCreateWorktree:
        final wt = await gitEngine.createWorktree(
          repoDir: payload['repoDir'] as String,
          branchName: payload['branchName'] as String,
          targetPath: payload['targetPath'] as String,
        );
        return {'worktree': wt.toJson()};

      case HostMethods.gitRemoveWorktree:
        await gitEngine.removeWorktree(
          repoDir: payload['repoDir'] as String,
          worktreePath: payload['worktreePath'] as String,
        );
        return {'removed': true};

      case HostMethods.gitStage:
        final paths = ((payload['paths'] as List?) ?? const [])
            .whereType<String>()
            .toList();
        await gitEngine.stageFiles(payload['executionDir'] as String, paths);
        return {'staged': true};

      case HostMethods.gitUnstage:
        final paths = ((payload['paths'] as List?) ?? const [])
            .whereType<String>()
            .toList();
        await gitEngine.unstageFiles(payload['executionDir'] as String, paths);
        return {'unstaged': true};

      case HostMethods.gitStageHunk:
        await gitEngine.stageHunk(
          payload['executionDir'] as String,
          payload['filePath'] as String,
          DiffHunk.fromJson((payload['hunk'] as Map).cast<String, Object?>()),
        );
        return {'staged': true};

      case HostMethods.gitStagedFiles:
        final paths = await gitEngine.listStagedPaths(
          payload['executionDir'] as String,
        );
        return {'paths': paths};

      case HostMethods.gitCommit:
        final sha = await gitEngine.commit(
          payload['executionDir'] as String,
          payload['message'] as String,
        );
        return {'sha': sha};

      default:
        throw UnsupportedError('Unknown git method: $method');
    }
  }
}
