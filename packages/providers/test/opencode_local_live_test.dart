import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// Runs one real turn through `opencode acp` on a local model, the way Auto
/// runs small turns. Opt in with the OpenCode model id, e.g.
///
///   CODEFUSION_LIVE_OPENCODE_MODEL=lmstudio/google/gemma-4-31b-qat \
///   dart test test/opencode_local_live_test.dart
void main() {
  final model = Platform.environment['CODEFUSION_LIVE_OPENCODE_MODEL'];

  test(
    'a local model answers and edits a file through OpenCode',
    () async {
      final dir = await Directory.systemTemp.createTemp('cf-local-');
      addTearDown(() => dir.delete(recursive: true));
      File('${dir.path}/notes.txt').writeAsStringSync('colour\n');
      final sw = Stopwatch()..start();
      final events =
          await AcpProviderAdapter(
                kind: ProviderKind.openCode,
                displayName: 'OpenCode',
                executablePath: 'opencode',
              )
              .runTurn(
                ProviderTurnRequest(
                  conversationId: 'live-local',
                  workingDirectory: dir.path,
                  prompt:
                      'In notes.txt, change the word "colour" to "color". '
                      'Change nothing else, then reply with the word DONE.',
                  model: model,
                  onPermissionRequest: (_, _, _) async => true,
                ),
              )
              .toList();
      sw.stop();
      final kinds = events.map((e) => e.kind).toList();
      final text = events
          .where((e) => e.kind == AgentEventKind.textDelta)
          .map((e) => e.text ?? '')
          .join();
      final failure = events
          .where((e) => e.kind == AgentEventKind.failed)
          .map((e) => e.errorMessage)
          .join('; ');
      stdout.writeln(
        'OpenCode $model: ${sw.elapsed.inSeconds}s, '
        '${events.length} events, tools: '
        '${events.where((e) => e.kind == AgentEventKind.toolCall).map((e) => e.toolName).join(', ')}',
      );
      stdout.writeln('Reply: ${text.trim()}');
      expect(failure, isEmpty);
      expect(kinds, contains(AgentEventKind.completed));
      expect(File('${dir.path}/notes.txt').readAsStringSync().trim(), 'color');
    },
    skip: model == null ? 'set CODEFUSION_LIVE_OPENCODE_MODEL' : false,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
