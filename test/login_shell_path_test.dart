import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion/services/login_shell_path.dart';
import 'package:flutter_test/flutter_test.dart';

/// A process that exits at once but keeps stdout open until killed, like a
/// shell whose rc file left a background job holding the pipe.
class _HeldProcess implements Process {
  _HeldProcess() {
    _stdin.stream.listen((_) {});
    _out.add(utf8.encode('__CF_PATH_START__/x__CF_PATH_END__'));
  }

  final _out = StreamController<List<int>>();
  final _err = StreamController<List<int>>();
  final _stdin = StreamController<List<int>>();
  final killed = <ProcessSignal>[];

  @override
  Stream<List<int>> get stdout => _out.stream;

  @override
  Stream<List<int>> get stderr => _err.stream;

  @override
  late final IOSink stdin = IOSink(_stdin.sink);

  @override
  Future<int> get exitCode => Future.value(0);

  @override
  int get pid => 1;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    killed.add(signal);
    unawaited(_out.close());
    unawaited(_err.close());
    return true;
  }
}

void main() {
  group('LoginShellPath', () {
    test(
      'asks zsh as an interactive login shell, so .zshrc PATH counts',
      () async {
        final calls = <(String, List<String>)>[];
        final path = LoginShellPath(
          environment: const {
            'SHELL': '/bin/zsh',
            'HOME': '/Users/me',
            'PATH': '/usr/bin:/bin',
          },
          isWindows: false,
          runner: (exe, args, timeout) async {
            calls.add((exe, args));
            return (
              exitCode: 0,
              stdout:
                  'banner\n__CF_PATH_START__/Users/me/.bun/bin:/usr/bin'
                  '__CF_PATH_END__',
            );
          },
        );
        final resolved = await path.resolve();
        expect(calls.single.$1, '/bin/zsh');
        expect(calls.single.$2.take(3), ['-i', '-l', '-c']);
        expect(resolved, startsWith('/Users/me/.bun/bin:/usr/bin'));
      },
    );

    test('bash is interactive too; other shells only login', () {
      expect(LoginShellPath.shellArgs('/bin/bash').first, '-i');
      expect(LoginShellPath.shellArgs('/opt/homebrew/bin/fish').take(2), [
        '-l',
        '-c',
      ]);
    });

    test(
      'output held open after the shell exits times out and is killed',
      () async {
        final proc = _HeldProcess();
        await expectLater(
          LoginShellPath.runProcess(
            () async => proc,
            const Duration(milliseconds: 100),
          ),
          throwsA(isA<TimeoutException>()),
        );
        expect(proc.killed, [ProcessSignal.sigkill]);
      },
    );

    test('falls back to the current PATH when the shell times out', () async {
      final resolved = await LoginShellPath(
        environment: const {'SHELL': '/bin/zsh', 'HOME': '', 'PATH': '/a'},
        runner: (_, _, _) => throw TimeoutException('slow'),
        isWindows: false,
      ).resolve();
      expect(resolved, startsWith('/a:'));
    });

    test('Windows uses its own PATH and starts no shell', () async {
      var ran = false;
      final resolved = await LoginShellPath(
        environment: const {'Path': r'C:\Windows;C:\Tools'},
        runner: (_, _, _) async {
          ran = true;
          return (exitCode: 0, stdout: '');
        },
        isWindows: true,
      ).resolve();
      expect(resolved, r'C:\Windows;C:\Tools');
      expect(ran, isFalse);
    });
  });
}
