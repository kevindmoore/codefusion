import 'package:codefusion/features/conversation/clamped_text.dart';
import 'package:codefusion/features/conversation/conversation_alerts_panel.dart';
import 'package:codefusion/features/home/state/conversation_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const script =
      "cat > /tmp/probe.sh <<'EOF'\n"
      'echo one\necho two\necho three\necho four\necho five\nEOF\n'
      'bash /tmp/probe.sh';

  test('a command repeated inside the message is shortened', () {
    expect(
      withoutEchoedCommand('Permission denied: Bash($script)', script),
      'Permission denied: Bash(…)',
    );
    expect(withoutEchoedCommand('Exit code 1', script), 'Exit code 1');
    expect(withoutEchoedCommand('Exit code 1', null), 'Exit code 1');
  });

  Future<void> pumpCard(WidgetTester tester, ConversationError error) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationAlertsPanel(
            permissions: const [],
            errors: [error],
            maxHeight: 600,
            onDenyPermission: (_) {},
            onAllowOncePermission: (_) {},
            onAllowAlwaysPermission: (_) {},
            onDismissError: (_) {},
            onClearErrors: () {},
          ),
        ),
      ),
    );
  }

  testWidgets('a denied multi-line command shows the command, not a wall', (
    tester,
  ) async {
    await pumpCard(
      tester,
      ConversationError(
        id: 'e1',
        conversationId: 'c1',
        title: 'Permission denied: Bash',
        message: 'Permission denied: Bash($script)',
        toolName: 'Bash',
        toolInput: '{"command":${_json(script)}}',
        kind: ConversationErrorKind.tool,
        createdAt: DateTime(2026),
      ),
    );

    // The command appears once (clamped), and the message no longer repeats it.
    expect(find.textContaining('bash /tmp/probe.sh'), findsNothing);
    expect(find.textContaining('cat > /tmp/probe.sh'), findsOneWidget);
    expect(find.text('Permission denied: Bash(…)'), findsOneWidget);
    expect(find.textContaining('Show all'), findsOneWidget);

    await tester.tap(find.textContaining('Show all'));
    await tester.pump();
    expect(find.textContaining('bash /tmp/probe.sh'), findsOneWidget);
    expect(find.text('Show less'), findsOneWidget);
  });

  testWidgets('a short command and message are shown whole', (tester) async {
    await pumpCard(
      tester,
      ConversationError(
        id: 'e2',
        conversationId: 'c1',
        title: 'Tool error: Bash',
        message: 'Exit code 1',
        toolName: 'Bash',
        toolInput: '{"command":"flutter test"}',
        kind: ConversationErrorKind.tool,
        createdAt: DateTime(2026),
      ),
    );

    // A recoverable tool error starts collapsed under "1 Tool Notice".
    await tester.tap(find.text('1 Tool Notice'));
    await tester.pump();

    expect(find.text('flutter test'), findsOneWidget);
    expect(find.text('Exit code 1'), findsOneWidget);
    expect(find.textContaining('Show all'), findsNothing);
  });
}

String _json(String s) =>
    '"${s.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll('\n', r'\n')}"';
