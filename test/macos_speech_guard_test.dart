import 'dart:io';

import 'package:codefusion/features/conversation/macos_speech_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const controlExe =
      '/Apps/CodeFusion Control.app/Contents/MacOS/CodeFusion Control';

  MacosSpeechGuard guard({
    required int responsible,
    String? exe = controlExe,
    Set<String> keys = const {},
  }) => MacosSpeechGuard(
    responsiblePid: () => responsible,
    executableOf: (_) async => exe,
    plistHas: (plist, key) async {
      expect(plist, '/Apps/CodeFusion Control.app/Contents/Info.plist');
      return keys.contains(key);
    },
  );

  test('launched on its own: speech is safe', () async {
    expect(await guard(responsible: pid).blockingLauncher(), isNull);
  });

  test('unknown responsible process: speech runs as before', () async {
    expect(await guard(responsible: -1).blockingLauncher(), isNull);
  });

  test('launcher without usage strings blocks and is named', () async {
    expect(
      await guard(
        responsible: pid + 1,
        keys: {'NSMicrophoneUsageDescription'},
      ).blockingLauncher(),
      'CodeFusion Control',
    );
  });

  test('launcher with both usage strings is fine', () async {
    expect(
      await guard(
        responsible: pid + 1,
        keys: MacosSpeechGuard.requiredKeys.toSet(),
      ).blockingLauncher(),
      isNull,
    );
  });

  test('a bare command-line launcher blocks', () async {
    expect(
      await guard(
        responsible: pid + 1,
        exe: '/usr/local/bin/tool',
      ).blockingLauncher(),
      'tool',
    );
  });

  test('real system lookup finds this process\'s launcher', () async {
    final name = await MacosSpeechGuard().blockingLauncher();
    // Whatever launched the test runner; just must not throw.
    expect(name, anyOf(isNull, isA<String>()));
  }, skip: !Platform.isMacOS);
}
