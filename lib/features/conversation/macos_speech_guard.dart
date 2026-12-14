import 'dart:ffi';
import 'dart:io';

/// On macOS, privacy prompts are charged to the app "responsible" for this
/// process. When CodeFusion is started by another app (CodeFusion Control,
/// a terminal, an IDE) that app's Info.plist must carry the microphone and
/// speech usage strings, or macOS kills CodeFusion the moment the mic is
/// touched. This checks first, so the mic can show a message instead.
class MacosSpeechGuard {
  MacosSpeechGuard({
    int Function()? responsiblePid,
    Future<String?> Function(int pid)? executableOf,
    Future<bool> Function(String plist, String key)? plistHas,
  }) : _responsiblePid = responsiblePid ?? _systemResponsiblePid,
       _executableOf = executableOf ?? _psExecutable,
       _plistHas = plistHas ?? _plutilHas;

  static const requiredKeys = [
    'NSMicrophoneUsageDescription',
    'NSSpeechRecognitionUsageDescription',
  ];

  final int Function() _responsiblePid;
  final Future<String?> Function(int pid) _executableOf;
  final Future<bool> Function(String plist, String key) _plistHas;

  /// Null when speech is safe to start; otherwise the name of the app that
  /// launched CodeFusion and lacks the usage strings.
  Future<String?> blockingLauncher() async {
    final responsible = _responsiblePid();
    if (responsible <= 0 || responsible == pid) return null;
    final exe = await _executableOf(responsible);
    if (exe == null) return 'the app that launched CodeFusion';
    final app = _enclosingApp(exe);
    final name = app == null
        ? exe.split('/').last
        : app.split('/').last.replaceAll(RegExp(r'\.app$'), '');
    if (app == null) return name;
    for (final key in requiredKeys) {
      if (!await _plistHas('$app/Contents/Info.plist', key)) return name;
    }
    return null;
  }

  /// `/X/Foo.app/Contents/MacOS/Foo` -> `/X/Foo.app`.
  static String? _enclosingApp(String exe) {
    final i = exe.indexOf('.app/Contents/');
    return i < 0 ? null : exe.substring(0, i + 4);
  }

  static int _systemResponsiblePid() {
    try {
      final f = DynamicLibrary.process()
          .lookupFunction<Int32 Function(Int32), int Function(int)>(
            'responsibility_get_pid_responsible_for_pid',
          );
      return f(pid);
    } on Object {
      return -1; // Unknown: let speech run as before.
    }
  }

  static Future<String?> _psExecutable(int p) async {
    final r = await Process.run('/bin/ps', ['-o', 'comm=', '-p', '$p']);
    final out = (r.stdout as String).trim();
    return r.exitCode == 0 && out.isNotEmpty ? out : null;
  }

  static Future<bool> _plutilHas(String plist, String key) async {
    final r = await Process.run('/usr/bin/plutil', [
      '-extract',
      key,
      'raw',
      plist,
    ]);
    return r.exitCode == 0;
  }
}
