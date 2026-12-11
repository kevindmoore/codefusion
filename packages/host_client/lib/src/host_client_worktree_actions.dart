import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// Worktrees, commit history and opening files in external tools.
extension HostClientWorktreeActions on HostClient {
  Future<List<GitWorktreeInfo>> listWorktrees(String rootPath) async {
    final res = await request(HostMethods.projectWorktrees, {
      'rootPath': rootPath,
    });
    final items = (res['worktrees'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(GitWorktreeInfo.fromJson).toList();
  }

  Future<List<Map<String, String>>> getGitLog(
    String executionDir, {
    int limit = 25,
  }) async {
    final res = await request(HostMethods.gitLog, {
      'executionDir': executionDir,
      'limit': limit,
    });
    final items = (res['commits'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return [
      for (final item in items)
        item.map((k, v) => MapEntry(k, v?.toString() ?? '')),
    ];
  }

  Future<GitWorktreeInfo> createWorktree({
    required String repoDir,
    required String branchName,
    required String targetPath,
  }) async {
    final res = await request(HostMethods.gitCreateWorktree, {
      'repoDir': repoDir,
      'branchName': branchName,
      'targetPath': targetPath,
    });
    return GitWorktreeInfo.fromJson(
      (res['worktree'] as Map).cast<String, Object?>(),
    );
  }

  Future<void> removeWorktree({
    required String repoDir,
    required String worktreePath,
  }) async {
    await request(HostMethods.gitRemoveWorktree, {
      'repoDir': repoDir,
      'worktreePath': worktreePath,
    });
  }

  /// The local branches, as seen from the worktree at [dir].
  Future<List<GitBranchInfo>> listBranches(String dir) async {
    final res = await request(HostMethods.gitBranches, {'executionDir': dir});
    return [
      for (final item in (res['branches'] as List? ?? const []))
        GitBranchInfo.fromJson((item as Map).cast<String, Object?>()),
    ];
  }

  /// Makes [branchName] from [dir]'s current commit and switches to it.
  Future<void> createBranch(String dir, String branchName) => request(
    HostMethods.gitCreateBranch,
    {'executionDir': dir, 'branchName': branchName},
  );

  /// Switches the worktree at [dir] to the existing [branchName].
  Future<void> switchBranch(String dir, String branchName) => request(
    HostMethods.gitSwitchBranch,
    {'executionDir': dir, 'branchName': branchName},
  );

  Future<void> openInExternalTool({
    required String toolId,
    required String targetPath,
    String? projectRoot,
    int? line,
    int? column,
  }) async {
    await request(HostMethods.externalToolOpen, {
      'toolId': toolId,
      'targetPath': targetPath,
      'projectRoot': ?projectRoot,
      'line': ?line,
      'column': ?column,
    });
  }
}
