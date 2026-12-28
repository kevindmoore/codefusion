import 'dart:convert';

import 'package:codefusion/features/conversation/permission_card.dart';
import 'package:codefusion/features/conversation/permission_exact_rule_card.dart';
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
          body: SingleChildScrollView(
            child: PermissionCard(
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
      ),
    );
    return chosen;
  }

  Future<void> alwaysDeny(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('deny-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Always deny'));
    await tester.pumpAndSettle();
  }

  testWidgets('three answers, and a chip naming what is remembered', (
    tester,
  ) async {
    await pumpCard(tester);
    expect(find.text('Deny'), findsOneWidget);
    expect(find.text('Allow once'), findsOneWidget);
    expect(find.text('Always allow'), findsOneWidget);
    // Always deny lives in the Deny menu, not on the card.
    expect(find.textContaining('Always deny'), findsNothing);
    expect(find.text('Always allow will remember:'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'ls *'), findsOneWidget);
    expect(find.text('ls -la /tmp'), findsOneWidget); // the request
  });

  testWidgets('one new exact command is named, and can be unchecked', (
    tester,
  ) async {
    // The screenshot case: everything but `kill` was already allowed.
    const cmd =
        'dart format a.dart >/dev/null && flutter test 2>&1 | tail -2 '
        '&& kill -USR2 64018 && echo restarted';
    final chosen = await pumpCard(
      tester,
      permission: const PendingPermission(
        requestId: 'r6',
        conversationId: 'c1',
        toolName: 'Bash',
        description: '{"command":"$cmd"}',
        exactRule: 'Bash($cmd)',
        broadRule: 'Bash(kill -USR2 64018)',
        segmentRules: ['Bash(kill -USR2 64018)'],
        alreadyAllowed: ['dart', 'flutter', 'tail', 'echo'],
      ),
    );
    expect(find.textContaining('this exact command'), findsNothing);
    expect(find.text('kill -USR2 64018 (only this)'), findsOneWidget);
    expect(
      find.text('Already allowed: dart, flutter, tail, echo'),
      findsOneWidget,
    );
    await tester.tap(find.text('Always allow'));
    expect(chosen.single.$3, ['Bash(kill -USR2 64018)']);

    // Unchecked: nothing to remember, so only Allow once is left.
    await tester.tap(find.text('kill -USR2 64018 (only this)'));
    await tester.pump();
    final always = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Always allow'),
    );
    expect(always.onPressed, isNull);
  });

  testWidgets('non-shell tools keep a plain line', (tester) async {
    await pumpCard(
      tester,
      permission: const PendingPermission(
        requestId: 'r7',
        conversationId: 'c1',
        toolName: 'WebFetch',
        description: '{"url":"https://example.com/a"}',
        exactRule: 'WebFetch(domain:example.com)',
        broadRule: 'WebFetch(domain:example.com)',
      ),
    );
    expect(
      find.text('Always allow remembers WebFetch(domain:example.com)'),
      findsOneWidget,
    );
    expect(find.byType(FilterChip), findsNothing);
  });

  testWidgets('Always allow and Always deny save the broad rule', (
    tester,
  ) async {
    final chosen = await pumpCard(tester);
    await tester.tap(find.text('Always allow'));
    await alwaysDeny(tester);
    expect(chosen, hasLength(2));
    expect(
      [chosen[0].$1, chosen[0].$2, chosen[0].$3],
      [
        true,
        PermissionRemember.broad,
        ['Bash(ls *)'],
      ],
    );
    expect(
      [chosen[1].$1, chosen[1].$2, chosen[1].$3],
      [
        false,
        PermissionRemember.broad,
        ['Bash(ls *)'],
      ],
    );
  });

  testWidgets('already-allowed commands are listed, not offered', (
    tester,
  ) async {
    final chosen = await pumpCard(
      tester,
      permission: const PendingPermission(
        requestId: 'r2',
        conversationId: 'c1',
        toolName: 'Bash',
        description: '{"command":"cd services/host && git status && dart test | tail -3"}',
        exactRule:
            'Bash(cd services/host && git status && dart test | tail -3)',
        broadRule: 'Bash(dart *)',
        segmentRules: ['Bash(dart *)'],
        alreadyAllowed: ['git', 'tail'],
      ),
    );
    expect(find.text('Already allowed: git, tail'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'dart *'), findsOneWidget);
    expect(find.byType(FilterChip), findsOneWidget);
    await tester.tap(find.text('Always allow'));
    expect(chosen.single.$3, ['Bash(dart *)']);
  });

  testWidgets('several new commands are chips; risky ones start unchecked', (
    tester,
  ) async {
    final chosen = await pumpCard(
      tester,
      permission: const PendingPermission(
        requestId: 'r3',
        conversationId: 'c1',
        toolName: 'Bash',
        description:
            '{"command":"flutter clean && rm -rf build && curl x | jq ."}',
        exactRule: 'Bash(flutter clean && rm -rf build && curl x | jq .)',
        broadRule: 'Bash(flutter *)',
        segmentRules: [
          'Bash(flutter *)',
          'Bash(rm -rf build)',
          'Bash(curl *)',
          'Bash(jq *)',
        ],
      ),
    );
    expect(
      find.text('Always allow will remember the checked ones:'),
      findsOneWidget,
    );
    expect(find.text('rm -rf build (only this)'), findsOneWidget);
    expect(find.text('rm *'), findsNothing);

    // Uncheck jq: rm (unchecked by default) and jq are not remembered, but
    // the whole command is still approved.
    await tester.tap(find.text('jq *'));
    await tester.pump();
    await tester.tap(find.text('Always allow'));
    await tester.pump();
    expect(chosen.single.$1, isTrue, reason: 'the command runs');
    expect(chosen.single.$3, ['Bash(flutter *)', 'Bash(curl *)']);

    // Checking rm remembers exactly that command.
    await tester.tap(find.text('rm -rf build (only this)'));
    await tester.pump();
    await tester.tap(find.text('Always allow'));
    await tester.pump();
    expect(chosen.last.$3, contains('Bash(rm -rf build)'));

    // Denying with several checked saves only this exact command.
    await alwaysDeny(tester);
    expect(chosen.last.$1, isFalse);
  });

  testWidgets('a long command is trimmed with Show all', (tester) async {
    final long = List.generate(60, (i) => 'echo line-$i').join(' && ');
    await pumpCard(
      tester,
      permission: PendingPermission(
        requestId: 'r4',
        conversationId: 'c1',
        toolName: 'Bash',
        description: '{"command":"$long"}',
        exactRule: 'Bash($long)',
        broadRule: 'Bash(echo *)',
      ),
    );
    expect(find.text('Show all'), findsOneWidget);
    await tester.tap(find.text('Show all'));
    await tester.pump();
    expect(find.text('Show less'), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
  });

  testWidgets('deny sits apart from allow and it all fits a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpCard(
      tester,
      permission: const PendingPermission(
        requestId: 'r5',
        conversationId: 'c1',
        toolName: 'Bash',
        description: '{"command":"cd /tmp && curl http://x | jq . && rm a"}',
        exactRule: 'Bash(cd /tmp && curl http://x | jq . && rm a)',
        broadRule: 'Bash(curl *)',
        segmentRules: ['Bash(curl *)', 'Bash(jq *)', 'Bash(rm a)'],
        alreadyAllowed: ['git'],
      ),
    );
    expect(tester.takeException(), isNull, reason: 'no overflow');
    final deny = tester.getCenter(find.text('Deny'));
    final allowOnce = tester.getCenter(find.text('Allow once'));
    final chip = tester.getCenter(find.text('curl *'));
    expect(chip.dy, lessThan(deny.dy));
    expect(deny.dx < allowOnce.dx || deny.dy < allowOnce.dy, isTrue);
  });

  testWidgets(
    'long compound exact rule breaks into steps and names the new command',
    (tester) async {
      const cmd =
          'export PATH="/Users/kevin/flutter/bin:\$PATH" && '
          'dart format lib/a.dart && '
          'flutter analyze && '
          'flutter test test/a_test.dart';
      final chosen = await pumpCard(
        tester,
        permission: const PendingPermission(
          requestId: 'r8',
          conversationId: 'c1',
          toolName: 'Bash',
          description: '{"command":"$cmd"}',
          exactRule: 'Bash($cmd)',
          broadRule: 'Bash($cmd)',
          segmentRules: ['Bash($cmd)'],
          alreadyAllowed: ['dart', 'flutter'],
        ),
      );

      expect(find.byType(PermissionExactRuleCard), findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.textContaining('Allowing: export'), findsOneWidget);
      expect(find.text('Already allowed: dart, flutter'), findsOneWidget);
      expect(find.text('&& dart format lib/a.dart'), findsOneWidget);
      expect(find.text('&& flutter analyze'), findsOneWidget);

      await tester.tap(find.text('Always allow'));
      expect(chosen.single.$3, ['Bash($cmd)']);

      // Unchecking the breakdown card disables Always allow.
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      final always = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Always allow'),
      );
      expect(always.onPressed, isNull);
    },
  );

  testWidgets(
    'compound exact rule with >4 steps collapses with Show all steps',
    (tester) async {
      const cmd =
          'export A=1 && echo 1 && echo 2 && echo 3 && echo 4 && echo 5';
      await pumpCard(
        tester,
        permission: const PendingPermission(
          requestId: 'r9',
          conversationId: 'c1',
          toolName: 'Bash',
          description: '{"command":"$cmd"}',
          exactRule: 'Bash($cmd)',
          broadRule: 'Bash($cmd)',
          segmentRules: ['Bash($cmd)'],
          alreadyAllowed: ['echo'],
        ),
      );

      expect(find.text('Show all 6 steps'), findsOneWidget);
      expect(find.text('&& echo 5'), findsNothing);

      await tester.tap(find.text('Show all 6 steps'));
      await tester.pump();
      expect(find.text('Show fewer steps'), findsOneWidget);
      expect(find.text('&& echo 5'), findsOneWidget);
    },
  );

  testWidgets(
    'subshell cd is stripped from summary and title counts all 5 steps',
    (tester) async {
      const cmd =
          'export PATH="/Users/kevin/flutter/bin:\$PATH" && '
          'dart format a.dart && '
          'dart analyze services/host && '
          '(cd services/host && dart test test/a_test.dart)';
      await pumpCard(
        tester,
        permission: PendingPermission(
          requestId: 'r10',
          conversationId: 'c1',
          toolName: 'Bash',
          description: jsonEncode({'command': cmd}),
          exactRule: 'Bash($cmd)',
          broadRule: 'Bash($cmd)',
          segmentRules: const ['Bash($cmd)'],
          alreadyAllowed: const ['dart'],
        ),
      );

      expect(find.text('Run 5 commands'), findsOneWidget);
      expect(find.textContaining('Allowing: export'), findsOneWidget);
      expect(find.textContaining('Allowing: export,'), findsNothing);
      expect(find.text('new'), findsOneWidget);
      expect(find.text('allowed'), findsNWidgets(2));
      expect(find.text('builtin'), findsOneWidget);

      await tester.tap(find.text('Show all 5 steps'));
      await tester.pump();
      expect(find.text('allowed'), findsNWidgets(3));
    },
  );

  testWidgets('without Host rules, the project-wide allow stays', (
    tester,
  ) async {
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
    expect(find.text('Allow for this project'), findsOneWidget);
    expect(find.byKey(const ValueKey('deny-menu')), findsNothing);
  });
}
