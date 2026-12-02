import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

extension HostClientGitActions on HostClient {
  Future<void> stageFiles(String executionDir, List<String> paths) => request(
    HostMethods.gitStage,
    {'executionDir': executionDir, 'paths': paths},
  );

  Future<void> unstageFiles(String executionDir, List<String> paths) => request(
    HostMethods.gitUnstage,
    {'executionDir': executionDir, 'paths': paths},
  );

  Future<void> stageHunk(String executionDir, String filePath, DiffHunk hunk) =>
      request(HostMethods.gitStageHunk, {
        'executionDir': executionDir,
        'filePath': filePath,
        'hunk': hunk.toJson(),
      });

  Future<List<String>> listStagedPaths(String executionDir) async {
    final res = await request(HostMethods.gitStagedFiles, {
      'executionDir': executionDir,
    });
    return ((res['paths'] as List?) ?? const []).whereType<String>().toList();
  }

  Future<String> commitChanges(String executionDir, String message) async {
    final res = await request(HostMethods.gitCommit, {
      'executionDir': executionDir,
      'message': message,
    });
    return (res['sha'] as String?) ?? '';
  }
}
