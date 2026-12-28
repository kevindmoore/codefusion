import 'dart:convert';

import 'package:codefusion/features/conversation/permission_card.dart';
import 'package:codefusion/features/home/state/pending_permission.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _show(
  WidgetTester tester, {
  required String command,
  List<String> rules = const [],
  List<String> allowed = const [],
  String? note,
  Map<String, Object?>? payload,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: PermissionCard(
          permission: PendingPermission.fromPayload({
            'requestId': 'r',
            'conversationId': 'c',
            'toolName': 'Bash',
            'description': jsonEncode({'command': command}),
            ...payload ??
                {
                  'exactRule': 'Bash($command)',
                  'broadRule': rules.first,
                  'segmentRules': rules,
                  'alreadyAllowed': allowed,
                  'note': note,
                },
          }),
          onDeny: () {},
          onAllowOnce: () {},
          onAllowAlways: () {},
          onRemember: (_, _, _) {},
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('names the program that is new, not the allowed cat', (
    tester,
  ) async {
    await _show(
      tester,
      command: 'cat a.txt | perl x.pl',
      rules: ['Bash(perl *)'],
      allowed: ['cat'],
    );
    expect(find.text('Asking because of: perl'), findsOneWidget);
  });

  testWidgets('with nothing worth remembering, only Allow once is offered', (
    tester,
  ) async {
    const command = 'cat a.txt > /etc/hosts';
    await _show(
      tester,
      payload: {
        'exactRule': 'Bash($command)',
        'broadRule': 'Bash($command)',
        'segmentRules': <String>[],
        'alreadyAllowed': ['cat'],
        'note': 'it uses /etc/hosts, outside the project',
      },
      command: command,
    );
    expect(
      find.text(
        'Can only be allowed once: it uses /etc/hosts, outside the project.',
      ),
      findsOneWidget,
    );
    expect(find.text('Allow once'), findsOneWidget);
    expect(find.text('Deny'), findsOneWidget);
    expect(find.textContaining('lways allow'), findsNothing);
    expect(find.text('Allow for this project'), findsNothing);
  });

  testWidgets('an older Host cannot offer an exact command either', (
    tester,
  ) async {
    await _show(
      tester,
      command: 'kill 1 && perl x.pl',
      payload: {
        'exactRule': 'Bash(kill 1 && perl x.pl)',
        'broadRule': 'Bash(kill 1)',
        'segmentRules': ['Bash(kill 1)', 'Bash(perl *)'],
      },
    );
    expect(find.textContaining('only this'), findsNothing);
    expect(find.text('perl *'), findsOneWidget);
  });

  testWidgets('says what will ask again next to what can be saved', (
    tester,
  ) async {
    await _show(
      tester,
      command: 'rm a && perl x.pl',
      rules: ['Bash(perl *)', 'Edit(/Users/me/notes/**)'],
      note: 'rm always asks',
    );
    expect(
      find.text(
        'Asking because of: perl, a file outside the project. '
        'Will ask again: rm always asks',
      ),
      findsOneWidget,
    );
    expect(find.text('files in /Users/me/notes/**'), findsOneWidget);
  });

  testWidgets('says nothing extra for a single new command', (tester) async {
    await _show(tester, command: 'perl x.pl', rules: ['Bash(perl *)']);
    expect(find.textContaining('Asking because'), findsNothing);
  });
}
