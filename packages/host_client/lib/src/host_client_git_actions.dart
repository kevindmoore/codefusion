import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

extension HostClientGitActions on HostClient {
  Future<List<GitChangedFile>> getChangedFiles(
    String executionDir,
    String baseSha, {
    String? mode,
  }) async {
    final res = await request(HostMethods.gitGetChanges, {
      'executionDir': executionDir,
      'baseSha': baseSha,
      'mode': ?mode,
    });
    final items = (res['files'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(GitChangedFile.fromJson).toList();
  }

  Future<List<DiffHunk>> getFileDiff(
    String executionDir,
    String baseSha,
    String filePath, {
    String? mode,
  }) async {
    final res = await request(HostMethods.gitGetFileDiff, {
      'executionDir': executionDir,
      'baseSha': baseSha,
      'filePath': filePath,
      'mode': ?mode,
    });
    final items = (res['hunks'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(DiffHunk.fromJson).toList();
  }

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

  Future<List<({String path, String name, bool isDir})>> listDirectory(
    String dirPath,
  ) async {
    final res = await request(HostMethods.fsList, {'dirPath': dirPath});
    final items = (res['entries'] as List? ?? const []).whereType<Map>().map(
      (m) => m.cast<String, Object?>(),
    );
    return [
      for (final item in items)
        (
          path: item['path'] as String? ?? '',
          name: item['name'] as String? ?? '',
          isDir: item['isDir'] == true,
        ),
    ];
  }

  Future<List<String>> readFileLines(String filePath) async {
    final res = await request(HostMethods.fsRead, {'filePath': filePath});
    return ((res['lines'] as List?) ?? const []).whereType<String>().toList();
  }
}
