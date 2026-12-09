import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

void main() {
  group('ProviderEnvironment.startFailure', () {
    test('a missing CLI names the program and the PATH searched', () {
      final msg = ProviderEnvironment.startFailure(
        const ProcessException('codex', [], 'No such file or directory', 2),
        'codex',
        {'PATH': '/usr/bin:/bin'},
      );
      expect(msg, contains('`codex` was not found'));
      expect(msg, contains("Host's PATH (/usr/bin:/bin)"));
    });

    test('an absolute path is reported as that path', () {
      final msg = ProviderEnvironment.startFailure(
        const ProcessException('/x/codex', [], 'No such file', 2),
        '/x/codex',
        {'PATH': '/usr/bin'},
      );
      expect(msg, contains('not found at /x/codex'));
    });

    test('other errors keep their own text', () {
      final e = StateError('boom');
      expect(ProviderEnvironment.startFailure(e, 'codex'), e.toString());
    });

    test(
      'a real spawn of a missing CLI fails with the readable message',
      () async {
        final events = await CodexAdapter(
          executablePath: 'codefusion-no-such-cli',
          environment: {'PATH': '/usr/bin:/bin'},
        ).runTurn(_request()).toList();
        expect(events.last.kind, AgentEventKind.failed);
        expect(events.last.errorMessage, contains('was not found'));
      },
    );
  });
}

ProviderTurnRequest _request() => ProviderTurnRequest(
  conversationId: 'c1',
  prompt: 'hi',
  workingDirectory: Directory.systemTemp.path,
);
