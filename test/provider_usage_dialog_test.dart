import 'dart:async';

import 'package:codefusion/features/conversation/provider_usage_dialog.dart';
import 'package:codefusion/features/conversation/usage_chip.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime.utc(2026, 12, 6, 5);

/// Answers `provider.usage` like a Host would.
class _FakeHost extends HostClient {
  _FakeHost(this.reports) : super(Uri.parse('ws://127.0.0.1:1/ws'));

  final List<ProviderUsageReport> reports;
  var calls = 0;

  /// When set, answers wait for it, like a slow provider.
  Completer<void>? gate;

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    if (method != HostMethods.providerUsage) {
      throw UnsupportedError(method);
    }
    calls++;
    await gate?.future;
    return {
      'reports': [for (final r in reports) r.toJson()],
    };
  }
}

final _reports = [
  const ProviderUsageReport(
    provider: ProviderKind.claudeCode,
    label: 'Claude',
    error: 'Not known yet: send a message in a Claude chat.',
  ),
  ProviderUsageReport(
    provider: ProviderKind.codex,
    label: 'Codex',
    plan: 'prolite',
    note: '2 free limit resets available',
    limits: [
      ProviderLimit(
        name: 'Weekly',
        used: 0.01,
        resetsAt: _now.add(const Duration(days: 5, hours: 3)),
      ),
    ],
  ),
  ProviderUsageReport(
    provider: ProviderKind.antigravity,
    label: 'Antigravity',
    limits: [
      ProviderLimit(
        group: 'Gemini Models',
        name: '5-hour',
        used: 0.92,
        resetsAt: _now.add(const Duration(hours: 2, minutes: 5)),
      ),
      const ProviderLimit(
        group: 'Claude and GPT models',
        name: 'Weekly',
        used: 0,
      ),
    ],
  ),
];

Future<_FakeHost> _open(WidgetTester tester, {WorkspaceStore? store}) async {
  final host = _FakeHost(_reports);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ProviderUsageDialog(
          store: store ?? WorkspaceStore(host),
          now: _now,
        ),
      ),
    ),
  );
  await tester.pump();
  return host;
}

void main() {
  testWidgets('every provider gets a card with its limits', (tester) async {
    await _open(tester);
    expect(find.text('Claude'), findsOneWidget);
    expect(find.text('Codex'), findsOneWidget);
    expect(find.text('Antigravity'), findsOneWidget);
    expect(find.text('prolite'), findsOneWidget);
    expect(find.text('Weekly'), findsOneWidget);
    expect(find.text('1% used · resets in 5d 3h'), findsOneWidget);
    expect(find.text('Gemini Models · 5-hour'), findsOneWidget);
    expect(find.text('92% used · resets in 2h 5m'), findsOneWidget);
    expect(find.text('Claude and GPT models · Weekly'), findsOneWidget);
    expect(find.text('0% used'), findsOneWidget);
    expect(find.text('2 free limit resets available'), findsOneWidget);
    expect(
      find.text('Not known yet: send a message in a Claude chat.'),
      findsOneWidget,
    );
  });

  testWidgets('Claude limits seen in this session fill in the gap', (
    tester,
  ) async {
    final store = WorkspaceStore(_FakeHost(_reports));
    store.usage.limits.value = const UsageSnapshot(
      fiveHour: UsageWindow(utilization: 0.11),
      sevenDay: UsageWindow(utilization: 0.16),
    );
    await _open(tester, store: store);
    expect(find.text('5-hour'), findsOneWidget);
    expect(find.text('11% used'), findsOneWidget);
    expect(find.text('16% used'), findsOneWidget);
    expect(find.textContaining('Not known yet'), findsNothing);
  });

  testWidgets('refresh asks the Host again', (tester) async {
    final store = WorkspaceStore(_FakeHost(_reports));
    await _open(tester, store: store);
    final host = store.client as _FakeHost;
    expect(host.calls, 1);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    expect(host.calls, 2);
  });

  testWidgets('the header usage chip opens the pop-up', (tester) async {
    final store = WorkspaceStore(_FakeHost(_reports));
    final now = DateTime.utc(2026);
    final conv = Conversation(
      id: 'c1',
      projectId: 'p1',
      title: 'Chat',
      provider: ProviderKind.lmStudio,
      createdAt: now,
      updatedAt: now,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationUsageChip(store: store, conversation: conv),
        ),
      ),
    );
    // No usage yet (and LM Studio never has any): the icon, captioned.
    expect(find.byType(UsageChip), findsNothing);
    expect(find.text('AI limits'), findsOneWidget);

    final host = store.client as _FakeHost;
    host.gate = Completer<void>();
    await tester.tap(find.byKey(const ValueKey('usage-limits-button')));
    await tester.pump();

    // While the Host is still reading: only a small progress dialog, not
    // the limits dialog stretched to full height.
    expect(find.text('Checking AI limits…'), findsOneWidget);
    expect(find.text('Usage limits'), findsNothing);
    // The visible card; Dialog itself spans the screen to centre it.
    final progress = tester.getSize(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(Material))
          .first,
    );
    expect(progress.height, lessThan(120));

    host.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Checking AI limits…'), findsNothing);
    expect(find.text('Usage limits'), findsOneWidget);
    expect(find.text('Codex'), findsOneWidget);
  });

  testWidgets('refresh keeps the cards up while it reads again', (
    tester,
  ) async {
    final store = WorkspaceStore(_FakeHost(_reports));
    await _open(tester, store: store);
    final host = store.client as _FakeHost..gate = Completer<void>();

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsWidgets);
    expect(find.text('Codex'), findsOneWidget);

    host.gate!.complete();
    await tester.pumpAndSettle();
    expect(host.calls, 2);
    expect(find.text('Codex'), findsOneWidget);
  });
}
