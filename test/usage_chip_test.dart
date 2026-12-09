import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/conversation/usage_chip.dart';
import 'package:codefusion/features/home/state/usage_tracker.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

Map<String, Object?> _event(String id, UsageSnapshot usage) => {
  'conversationId': id,
  'usage': usage.toJson(),
};

void main() {
  group('UsageTracker', () {
    test('keeps context per conversation and limits for the account', () {
      final tracker = UsageTracker();
      final resets = DateTime.utc(2026, 12, 4, 20);
      tracker.apply(
        _event(
          'a',
          UsageSnapshot(
            contextTokens: 20000,
            model: 'claude-haiku-5-5',
            fiveHour: UsageWindow(utilization: 0.33, resetsAt: resets),
          ),
        ),
      );
      tracker.apply(_event('a', const UsageSnapshot(contextWindow: 1000000)));
      tracker.apply(_event('b', const UsageSnapshot(contextTokens: 5)));

      final a = tracker.forConversation('a')!;
      expect(a.contextFraction, closeTo(0.02, 0.0001));
      expect(a.fiveHour!.percent, 33);
      // Chat b has no window yet, but sees the account limit.
      final b = tracker.forConversation('b')!;
      expect(b.contextTokens, 5);
      expect(b.contextFraction, isNull);
      expect(b.fiveHour!.percent, 33);
    });

    test('a model change forgets the old window until the result says', () {
      final tracker = UsageTracker();
      tracker.apply(
        _event(
          'a',
          const UsageSnapshot(
            contextTokens: 100,
            contextWindow: 200000,
            model: 'model-a',
          ),
        ),
      );
      tracker.apply(
        _event('a', const UsageSnapshot(contextTokens: 300, model: 'model-b')),
      );
      expect(tracker.forConversation('a')!.contextWindow, isNull);
    });

    test('nothing is known until something is reported', () {
      expect(UsageTracker().forConversation('a'), isNull);
    });
  });

  group('UsageChip text', () {
    test('compact token counts', () {
      expect(UsageChip.compact(845), '845');
      expect(UsageChip.compact(1200), '1.2k');
      expect(UsageChip.compact(45000), '45k');
      expect(UsageChip.compact(1000000), '1.0M');
    });

    test('reset countdown', () {
      final now = DateTime.utc(2026, 12, 4, 12);
      expect(
        UsageChip.resetIn(now.add(const Duration(hours: 2, minutes: 10)), now),
        'resets in 2h 10m',
      );
      expect(
        UsageChip.resetIn(now.add(const Duration(days: 3, hours: 4)), now),
        'resets in 3d 4h',
      );
      expect(
        UsageChip.resetIn(now.subtract(const Duration(minutes: 1)), now),
        'resets now',
      );
    });
  });

  testWidgets('the chip shows context and limits, and a tooltip explains', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 4, 12);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsageChip(
            now: now,
            usage: UsageSnapshot(
              contextTokens: 20000,
              contextWindow: 1000000,
              model: 'claude-haiku-5-5',
              fiveHour: UsageWindow(
                utilization: 0.33,
                resetsAt: now.add(const Duration(hours: 2)),
              ),
              sevenDay: const UsageWindow(utilization: 0.14),
            ),
          ),
        ),
      ),
    );
    expect(find.text('ctx 2% · 5h 33% · wk 14%'), findsOneWidget);
    final tip = tester.widget<Tooltip>(find.byType(Tooltip)).message!;
    expect(tip, contains('Context: 20k of 1.0M tokens'));
    expect(tip, contains('Claude 5-hour limit: 33% used, resets in 2h 0m'));
    expect(tip, contains('Claude weekly limit: 14% used'));
    expect(tip, contains("Click for every provider's limits"));
  });

  group('in the conversation header', () {
    Future<WorkspaceStore> pump(WidgetTester tester, ProviderKind kind) async {
      final store = WorkspaceStore(
        HostClient(Uri.parse('ws://127.0.0.1:1/ws')),
      );
      final now = DateTime.utc(2026);
      store.projects.value = [
        Project(
          id: 'p1',
          name: 'Demo',
          rootPath: '/tmp/demo',
          createdAt: now,
          updatedAt: now,
        ),
      ];
      store.selectedProjectId.value = 'p1';
      store.conversationsByProject.value = {
        'p1': [
          Conversation(
            id: 'c1',
            projectId: 'p1',
            title: 'Chat',
            provider: kind,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      };
      store.selectedConversationId.value = 'c1';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConversationPanel(store: store, onReviewChanges: () {}),
          ),
        ),
      );
      await tester.pump();
      return store;
    }

    String summary(WidgetTester tester) => tester
        .widget<Text>(find.byKey(const ValueKey('usage-panel-summary')))
        .data!;

    testWidgets('a Claude chat shows its usage once it arrives', (
      tester,
    ) async {
      final store = await pump(tester, ProviderKind.claudeCode);
      expect(summary(tester), 'Claude · default model');
      store.usage.apply(
        _event(
          'c1',
          const UsageSnapshot(
            contextTokens: 5000,
            contextWindow: 200000,
            fiveHour: UsageWindow(utilization: 0.5),
          ),
        ),
      );
      await tester.pump();
      expect(summary(tester), 'Claude · default model · context 3% · 5h 50%');
    });

    testWidgets('a Codex chat shows its context, never Claude limits', (
      tester,
    ) async {
      final store = await pump(tester, ProviderKind.codex);
      store.usage.limits.value = const UsageSnapshot(
        fiveHour: UsageWindow(utilization: 0.9),
      );
      store.usage.apply(
        _event(
          'c1',
          const UsageSnapshot(contextTokens: 21662, contextWindow: 272000),
        ),
      );
      await tester.pump();
      expect(summary(tester), 'Codex · default model · context 8%');
    });

    testWidgets('a Gemini chat without a window shows the token count', (
      tester,
    ) async {
      final store = await pump(tester, ProviderKind.antigravity);
      store.usage.apply(
        _event('c1', const UsageSnapshot(contextTokens: 53000)),
      );
      await tester.pump();
      expect(summary(tester), 'Antigravity · default model · 53k tokens');
    });

    testWidgets('an LM Studio chat shows no usage chip', (tester) async {
      final store = await pump(tester, ProviderKind.lmStudio);
      store.usage.apply(_event('c1', const UsageSnapshot(contextTokens: 5000)));
      store.usage.limits.value = const UsageSnapshot(
        fiveHour: UsageWindow(utilization: 0.9),
      );
      await tester.pump();
      expect(summary(tester), 'LM Studio · default model');
    });
  });
}
