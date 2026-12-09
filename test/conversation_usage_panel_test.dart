import 'dart:async';

import 'package:codefusion/features/conversation/conversation_usage_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime.utc(2026, 12, 9, 5);

/// Answers `provider.usage` like a Host would.
class _FakeHost extends HostClient {
  _FakeHost() : super(Uri.parse('ws://127.0.0.1:1/ws'));

  var calls = 0;
  Completer<void>? gate;

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    if (method != HostMethods.providerUsage) throw UnsupportedError(method);
    calls++;
    await gate?.future;
    return {
      'reports': [
        const ProviderUsageReport(
          provider: ProviderKind.claudeCode,
          label: 'Claude',
          error: 'Not known yet: send a message in a Claude chat.',
        ).toJson(),
        ProviderUsageReport(
          provider: ProviderKind.codex,
          label: 'Codex',
          limits: [
            ProviderLimit(
              name: 'Weekly',
              used: 0.92,
              resetsAt: _now.add(const Duration(hours: 2, minutes: 5)),
            ),
          ],
        ).toJson(),
      ],
    };
  }
}

Conversation _conv({String? model}) => Conversation(
  id: 'c1',
  projectId: 'p1',
  title: 'Chat',
  model: model,
  createdAt: _now,
  updatedAt: _now,
);

Future<(WorkspaceStore, _FakeHost)> _pump(
  WidgetTester tester, {
  String? model,
}) async {
  final host = _FakeHost();
  final store = WorkspaceStore(host);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            ConversationUsagePanel(
              store: store,
              conversation: _conv(model: model),
              now: _now,
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
  return (store, host);
}

String _summary(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('usage-panel-summary')))
    .data!;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('closed, one line names the provider and model', (tester) async {
    final (_, host) = await _pump(tester, model: 'opus');
    expect(_summary(tester), 'Claude · Claude Opus 5.5');
    expect(find.byKey(const ValueKey('usage-panel-details')), findsNothing);
    // Nothing is read from the Host until it is opened.
    expect(host.calls, 0);
  });

  testWidgets('the line carries context and Claude limits once known', (
    tester,
  ) async {
    final (store, _) = await _pump(tester);
    store.usage.limits.value = const UsageSnapshot(
      fiveHour: UsageWindow(utilization: 0.33),
      sevenDay: UsageWindow(utilization: 0.14),
    );
    await tester.pump();
    expect(_summary(tester), contains('5h 33% · week 14%'));
  });

  testWidgets('tapping opens the limits in place, no dialog', (tester) async {
    final (_, host) = await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('usage-panel-toggle')));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(host.calls, 1);
    expect(find.text('This chat\'s context'), findsOneWidget);
    expect(find.text('Codex'), findsOneWidget);
    expect(find.text('92% used · resets in 2h 5m'), findsOneWidget);
    expect(
      find.text('Not known yet: send a message in a Claude chat.'),
      findsOneWidget,
    );

    // Tapping again closes it; the open state is remembered.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(ConversationUsagePanel.openPreference), isTrue);
    await tester.tap(find.byKey(const ValueKey('usage-panel-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Codex'), findsNothing);
    expect(prefs.getBool(ConversationUsagePanel.openPreference), isFalse);
  });

  testWidgets('left open last time, it opens and reads the limits', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      ConversationUsagePanel.openPreference: true,
    });
    final (_, host) = await _pump(tester);
    await tester.pumpAndSettle();
    expect(host.calls, 1);
    expect(find.text('Codex'), findsOneWidget);
  });

  testWidgets('refresh keeps the cards up while it reads again', (
    tester,
  ) async {
    final (_, host) = await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('usage-panel-toggle')));
    await tester.pumpAndSettle();

    host.gate = Completer<void>();
    await tester.tap(find.byTooltip('Refresh limits'));
    await tester.pump();
    expect(find.text('Codex'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsWidgets);

    host.gate!.complete();
    await tester.pumpAndSettle();
    expect(host.calls, 2);
  });

  testWidgets('Claude limits seen this session fill in the card', (
    tester,
  ) async {
    final (store, _) = await _pump(tester);
    store.usage.limits.value = const UsageSnapshot(
      fiveHour: UsageWindow(utilization: 0.11),
    );
    await tester.tap(find.byKey(const ValueKey('usage-panel-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('5-hour'), findsOneWidget);
    expect(find.text('11% used'), findsOneWidget);
    expect(find.textContaining('Not known yet: send'), findsNothing);
  });
}
