import 'package:codefusion/features/conversation/permission_card.dart';
import 'package:codefusion/features/home/state/pending_permission.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<List<(bool, PermissionRemember, List<String>)>> pumpCard(
    WidgetTester tester, {
    PendingPermission? permission,
  }) async {
    final chosen = <(bool, PermissionRemember, List<String>)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PermissionCard(
            permission:
                permission ??
                const PendingPermission(
                  requestId: 'r1',
                  conversationId: 'c1',
                  toolName: 'Bash',
                  description: '{"command":"ls -la /tmp"}',
                  exactRule: 'Bash(ls -la /tmp)',
                  broadRule: 'Bash(ls *)',
                ),
            onDeny: () {},
            onAllowOnce: () {},
            onAllowAlways: () {},
            onRemember: (allow, remember, rules) =>
                chosen.add((allow, remember, rules)),
          ),
        ),
      ),
    );
    return chosen;
  }

  testWidgets('shows the program-wide rule and no exact-command choice', (
    tester,
  ) async {
    await pumpCard(tester);
    expect(find.text('Always for: ls *'), findsOneWidget);
    expect(find.text('Always Allow'), findsOneWidget);
    expect(find.text('Always Deny'), findsOneWidget);
    expect(find.textContaining('exactly'), findsNothing);
    expect(find.textContaining('ls -la /tmp'), findsWidgets); // the request
    expect(find.text('Always…'), findsNothing);
  });

  testWidgets('Always Allow and Always Deny save the broad rule', (
    tester,
  ) async {
    final chosen = await pumpCard(tester);
    await tester.tap(find.text('Always Allow'));
    await tester.tap(find.text('Always Deny'));
    expect(chosen, hasLength(2));
    expect(chosen[0].$1, isTrue);
    expect(chosen[0].$2, PermissionRemember.broad);
    expect(chosen[0].$3, ['Bash(ls *)']);
    expect(chosen[1].$1, isFalse);
    expect(chosen[1].$2, PermissionRemember.broad);
    expect(chosen[1].$3, ['Bash(ls *)']);
  });

  testWidgets(
    'compound command shows toggleable per-part chips with cd unchecked by default',
    (tester) async {
      final chosen = await pumpCard(
        tester,
        permission: const PendingPermission(
          requestId: 'r2',
          conversationId: 'c1',
          toolName: 'Bash',
          description: '{"command":"cd /tmp && curl http://localhost | jq ."}',
          exactRule: 'Bash(cd /tmp && curl http://localhost | jq .)',
          broadRule: 'Bash(curl *)',
          segmentRules: ['Bash(cd *)', 'Bash(curl *)', 'Bash(jq *)'],
        ),
      );

      expect(find.text('cd *'), findsOneWidget);
      expect(find.text('curl *'), findsOneWidget);
      expect(find.text('jq *'), findsOneWidget);

      // Default selection excludes `cd *`; uncheck `jq *` so only `curl *` is saved.
      await tester.tap(find.text('jq *'));
      await tester.pump();
      await tester.tap(find.text('Allow & remember 1'));
      await tester.pump();
      expect(chosen, hasLength(1));
      expect(chosen.single.$1, isTrue);
      expect(chosen.single.$2, PermissionRemember.broad);
      expect(chosen.single.$3, ['Bash(curl *)']);

      // Re-enable `cd *` and click Always Deny to save `cd *` + `curl *`.
      await tester.tap(find.text('cd *'));
      await tester.pump();
      await tester.tap(find.text('Always Deny'));
      await tester.pump();
      expect(chosen, hasLength(2));
      expect(chosen.last.$1, isFalse);
      expect(chosen.last.$2, PermissionRemember.broad);
      expect(chosen.last.$3, ['Bash(cd *)', 'Bash(curl *)']);
    },
  );

  testWidgets('rm starts unchecked, and allowing still approves the whole '
      'command while remembering only the checked parts', (tester) async {
    final chosen = await pumpCard(
      tester,
      permission: const PendingPermission(
        requestId: 'r3',
        conversationId: 'c1',
        toolName: 'Bash',
        description:
            '{"command":"flutter clean && rm -rf build && git status"}',
        exactRule: 'Bash(flutter clean && rm -rf build && git status)',
        broadRule: 'Bash(flutter *)',
        segmentRules: ['Bash(flutter *)', 'Bash(rm -rf build)', 'Bash(git *)'],
      ),
    );
    expect(find.text('Remember next time:'), findsOneWidget);
    // rm is offered only as this exact command, never `rm *`.
    expect(find.text('rm -rf build (only this)'), findsOneWidget);
    expect(find.text('rm *'), findsNothing);
    await tester.tap(find.text('Allow & remember 2'));
    await tester.pump();
    expect(chosen.single.$1, isTrue, reason: 'the command runs');
    expect(chosen.single.$3, ['Bash(flutter *)', 'Bash(git *)']);

    // Checking it remembers exactly that command.
    await tester.tap(find.text('rm -rf build (only this)'));
    await tester.pump();
    await tester.tap(find.text('Allow & remember 3'));
    await tester.pump();
    expect(chosen.last.$3, contains('Bash(rm -rf build)'));
  });

  testWidgets('deny buttons sit apart from allow buttons and fit a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpCard(
      tester,
      permission: const PendingPermission(
        requestId: 'r4',
        conversationId: 'c1',
        toolName: 'Bash',
        description: '{"command":"cd /tmp && curl http://x | jq . && rm a"}',
        exactRule: 'Bash(cd /tmp && curl http://x | jq . && rm a)',
        broadRule: 'Bash(curl *)',
        segmentRules: ['Bash(curl *)', 'Bash(jq *)', 'Bash(rm a)'],
      ),
    );
    expect(tester.takeException(), isNull, reason: 'no overflow');
    final deny = tester.getCenter(find.text('Deny'));
    final allowOnce = tester.getCenter(find.text('Allow Once'));
    final chip = tester.getCenter(find.text('curl *'));
    // Chips come first, then the buttons; deny is left of or above allow.
    expect(chip.dy, lessThan(deny.dy));
    expect(deny.dx < allowOnce.dx || deny.dy < allowOnce.dy, isTrue);
  });

  testWidgets('without Host rules the old Allow Always stays', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PermissionCard(
            permission: const PendingPermission(
              requestId: 'r1',
              conversationId: 'c1',
              toolName: 'Bash',
              description: '{}',
            ),
            onDeny: () {},
            onAllowOnce: () {},
            onAllowAlways: () {},
            onRemember: (_, _, _) {},
          ),
        ),
      ),
    );
    expect(find.text('Allow Always'), findsOneWidget);
    expect(find.text('Always Deny'), findsNothing);
  });
}
