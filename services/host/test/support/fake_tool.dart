import 'dart:io';

/// A stand-in command-line tool for tests: a shell script on macOS/Linux,
/// a `.cmd` file on Windows (how npm and Flutter install tools there, so
/// the Host's handling of those is exercised too).
class FakeTool {
  const FakeTool._();

  /// Writes the tool [name] in [dir] and returns its path. [sh] is the
  /// script body after `#!/bin/sh`; [cmd] is the batch file body (lines
  /// end in CRLF; `@echo off` is added).
  static String write(
    Directory dir,
    String name, {
    required String sh,
    required String cmd,
  }) {
    if (Platform.isWindows) {
      final path = '${dir.path}\\$name.cmd';
      final body = '@echo off\n$cmd'.replaceAll('\r\n', '\n');
      File(path).writeAsStringSync('${body.replaceAll('\n', '\r\n')}\r\n');
      return path;
    }
    final path = '${dir.path}/$name';
    File(path).writeAsStringSync('#!/bin/sh\n$sh\n');
    final chmod = Process.runSync('chmod', ['+x', path]);
    if (chmod.exitCode != 0) throw StateError('chmod: ${chmod.stderr}');
    return path;
  }

  /// A tool that runs the Dart program [script] with its arguments.
  static String dart(Directory dir, String name, String script) {
    final dart = Platform.resolvedExecutable;
    return write(
      dir,
      name,
      sh: 'exec "$dart" "$script" "\$@"',
      cmd: '"$dart" "$script" %*',
    );
  }

  /// Batch lines that wait about [seconds] (`timeout` needs a console,
  /// which a test's child process doesn't have).
  static String cmdSleep(int seconds) =>
      'ping -n ${seconds + 1} 127.0.0.1 >nul';
}
