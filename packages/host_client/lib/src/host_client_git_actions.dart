import 'dart:convert';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// A text file opened for editing: its content with `\n` line endings, the
/// modified time used to detect a change before saving, and whether it is
/// saved back with `\r\n`.
typedef EditableFile = ({
  String content,
  int? modifiedMs,
  bool crlf,
  String? error,
});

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

  /// A changed image's two sides: null where that side has no file (a new
  /// or deleted image) or was too large to send ([tooLarge]).
  Future<({Uint8List? before, Uint8List? after, bool tooLarge})> getFileImages(
    String executionDir,
    String baseSha,
    String filePath, {
    String? mode,
  }) async {
    final res = await request(HostMethods.gitFileImages, {
      'executionDir': executionDir,
      'baseSha': baseSha,
      'filePath': filePath,
      'mode': ?mode,
    });
    Uint8List? decode(Object? v) => v is String ? base64Decode(v) : null;
    return (
      before: decode(res['before']),
      after: decode(res['after']),
      tooLarge: res['tooLarge'] == true,
    );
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

  /// A commit message AI wrote for the staged changes, or for all of them
  /// when nothing is staged. [notes] is what the user already typed.
  Future<String> suggestCommitMessage(
    String executionDir, {
    String notes = '',
  }) async {
    final res = await request(HostMethods.gitSuggestCommitMessage, {
      'executionDir': executionDir,
      'notes': notes,
    });
    return (res['message'] as String?) ?? '';
  }

  Future<String> pushChanges(String executionDir) async {
    final res = await request(HostMethods.gitPush, {
      'executionDir': executionDir,
    });
    return (res['output'] as String?) ?? '';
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

  /// The files below [dirPath] that [name], perhaps a shortened path, can
  /// mean.
  Future<List<String>> findFiles(String dirPath, String name) async {
    final res = await request(HostMethods.fsFind, {
      'dirPath': dirPath,
      'name': name,
    });
    return ((res['paths'] as List?) ?? const []).whereType<String>().toList();
  }

  Future<List<String>> readFileLines(String filePath) async {
    final res = await request(HostMethods.fsRead, {'filePath': filePath});
    return ((res['lines'] as List?) ?? const []).whereType<String>().toList();
  }

  /// A text file's exact content for editing. [error] says why it cannot be
  /// edited (binary, too large, gone).
  Future<EditableFile> readFileText(String filePath) async {
    final res = await request(HostMethods.fsReadText, {'filePath': filePath});
    return (
      content: res['content'] as String? ?? '',
      modifiedMs: res['modifiedMs'] as int?,
      crlf: res['crlf'] == true,
      error: res['error'] as String?,
    );
  }

  /// Saves [content]. When the file changed after [file] was read, nothing
  /// is written and [conflict] is true, unless [force] overwrites it.
  Future<({bool saved, bool conflict, int? modifiedMs})> writeFileText(
    String filePath,
    String content, {
    required EditableFile file,
    bool force = false,
  }) async {
    final res = await request(HostMethods.fsWriteText, {
      'filePath': filePath,
      'content': content,
      'expectedModifiedMs': ?file.modifiedMs,
      'crlf': file.crlf,
      'force': force,
    });
    return (
      saved: res['saved'] == true,
      conflict: res['conflict'] == true,
      modifiedMs: res['modifiedMs'] as int?,
    );
  }
}
