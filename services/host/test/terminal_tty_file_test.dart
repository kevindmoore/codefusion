@TestOn('mac-os || linux')
library;

import 'dart:io';

import 'package:codefusion_host/src/terminals/terminal_manager.dart';
import 'package:test/test.dart';

void main() {
  test('the shell tty is recorded in a private, unguessable folder', () async {
    final project = Directory.systemTemp.createTempSync('cf_tty_project_');
    final before = _ttyDirs();
    final manager = TerminalManager(shell: '/bin/sh', shellArgs: const []);
    addTearDown(() async {
      await manager.dispose();
      project.deleteSync(recursive: true);
    });
    final info = await manager.open(
      projectId: 'p',
      workingDirectory: project.path,
    );
    final predictable = File(
      '${Directory.systemTemp.path}/codefusion-${info.id}.tty',
    );
    Directory? mine;
    for (var i = 0; i < 200 && mine == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      for (final d in _ttyDirs().difference(before)) {
        final f = File('$d/tty');
        if (f.existsSync() && f.readAsStringSync().startsWith('/dev/')) {
          mine = Directory(d);
        }
      }
    }
    expect(mine, isNotNull, reason: 'tty recorded under codefusion-tty-*');
    expect(mine!.statSync().modeString(), 'rwx------');
    expect(predictable.existsSync(), isFalse);

    await manager.close(info.id);
    for (var i = 0; i < 100 && mine.existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(mine.existsSync(), isFalse, reason: 'removed when the shell ends');
  });
}

Set<String> _ttyDirs() => {
  for (final e in Directory.systemTemp.listSync())
    if (e is Directory && e.path.split('/').last.startsWith('codefusion-tty-'))
      e.path,
};
