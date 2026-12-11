@TestOn('windows')
library;

import 'dart:convert';
import 'dart:io';

import 'package:core/io.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cf_cmd_');
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  test('a batch file gets every argument exactly, and runs nothing', () async {
    final marker = File('${dir.path}\\pwned.txt');
    File('${dir.path}\\echo_args.dart').writeAsStringSync(
      "import 'dart:convert';\n"
      'void main(List<String> a) => print(jsonEncode(a));\n',
    );
    // Forwards its arguments with %*, the way flutter.bat and npm.cmd do.
    final tool = File('${dir.path}\\tool.cmd')
      ..writeAsStringSync(
        '@"${Platform.resolvedExecutable}" '
        '"${dir.path}\\echo_args.dart" %*\r\n',
      );
    final args = [
      'run',
      // Started directly, this one writes the marker file.
      'fix "this & echo x > ${marker.path}',
      'a|b',
      '50% and %PATH%',
      '^caret (paren) <in> ;,=',
      'trailing\\',
      r'C:\path with spaces\',
      'say "hi"',
      '',
    ];
    final command = ProcessCommand.resolve(tool.path, args);
    expect(command.executable, isNot(tool.path), reason: 'via cmd.exe');
    final result = await Process.run(
      command.executable,
      command.arguments,
      environment: command.environmentFor(null),
      runInShell: false,
    );
    expect(result.exitCode, 0, reason: '${result.stderr}');
    final printed = (result.stdout as String).trim().split('\n').last;
    expect(jsonDecode(printed), args);
    expect(marker.existsSync(), isFalse);
  });

  test('a line break is refused for a batch file', () {
    final tool = File('${dir.path}\\tool.bat')..writeAsStringSync('@echo %*');
    expect(
      () => ProcessCommand.resolve(tool.path, ['one\ntwo']),
      throwsA(isA<ProcessException>()),
    );
  });

  test('an .exe starts as it is', () {
    final command = ProcessCommand.resolve(Platform.resolvedExecutable, [
      'a "b',
    ]);
    expect(command.executable, Platform.resolvedExecutable);
    expect(command.arguments, ['a "b']);
    expect(command.environment, isEmpty);
  });

  for (final (format, shim) in [
    (
      'current',
      '@ECHO off\r\nGOTO start\r\n:find_dp0\r\nSET dp0=%~dp0\r\nEXIT /b\r\n'
          ':start\r\nSETLOCAL\r\nCALL :find_dp0\r\n'
          'IF EXIST "%dp0%\\node.exe" (\r\n  SET "_prog=%dp0%\\node.exe"\r\n'
          ') ELSE (\r\n  SET "_prog=node"\r\n)\r\n'
          'endLocal & goto #_undefined_# 2>NUL || title %COMSPEC% & '
          '"%_prog%"  "%dp0%\\node_modules\\tool\\cli.js" %*\r\n',
    ),
    (
      'older',
      '@IF EXIST "%~dp0\\node.exe" (\r\n'
          '  "%~dp0\\node.exe"  "%~dp0\\node_modules\\tool\\cli.js" %*\r\n'
          ') ELSE (\r\n  node  "%~dp0\\node_modules\\tool\\cli.js" %*\r\n)\r\n',
    ),
  ]) {
    test('an npm shim ($format format) runs its script with node', () {
      final script = File('${dir.path}\\node_modules\\tool\\cli.js')
        ..createSync(recursive: true);
      final node = File('${dir.path}\\node.exe')..writeAsStringSync('');
      final cmd = File('${dir.path}\\tool.cmd')..writeAsStringSync(shim);
      final command = ProcessCommand.resolve(cmd.path, ['-p', 'a\n"b" & c']);
      expect(command.executable, node.path);
      expect(command.arguments, [script.path, '-p', 'a\n"b" & c']);
      expect(command.environment, isEmpty);
    });
  }
}
