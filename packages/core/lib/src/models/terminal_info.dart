/// A shell the Host runs for the user in a project's folder.
class TerminalInfo {
  const TerminalInfo({
    required this.id,
    required this.projectId,
    required this.workingDirectory,
    this.exitCode,
  });

  factory TerminalInfo.fromJson(Map<String, Object?> json) => TerminalInfo(
    id: json['id'] as String,
    projectId: json['projectId'] as String,
    workingDirectory: json['workingDirectory'] as String,
    exitCode: json['exitCode'] as int?,
  );

  final String id;
  final String projectId;
  final String workingDirectory;

  /// Set once the shell has exited.
  final int? exitCode;

  bool get isRunning => exitCode == null;

  TerminalInfo exited(int code) => TerminalInfo(
    id: id,
    projectId: projectId,
    workingDirectory: workingDirectory,
    exitCode: code,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'projectId': projectId,
    'workingDirectory': workingDirectory,
    'exitCode': ?exitCode,
  };
}
