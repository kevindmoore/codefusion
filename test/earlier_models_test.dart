import 'package:codefusion/features/conversation/conversation_model_picker.dart';
import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/default_chat_setting.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signals/signals_flutter.dart';

import 'support/fake_host_client.dart';

const _levels = ['low', 'medium', 'high'];
const _models = <ModelOption>[
  (id: 'opus', label: 'Claude Opus 5.6', levels: _levels),
  (id: 'sonnet', label: 'Claude Sonnet 5.6', levels: _levels),
  (id: 'claude-opus-5-5', label: 'Claude Opus 5.5', levels: _levels),
  (id: 'claude-sonnet-5-5', label: 'Claude Sonnet 5.5', levels: _levels),
];

WorkspaceStore _store({String model = 'opus', bool discovered = true}) {
  final now = DateTime.utc(2026);
  final store = WorkspaceStore(FakeHostClient(connected: false));
  store.conversationsByProject.value = {
    'p1': [
      Conversation(
        id: 'c1',
        projectId: 'p1',
        title: 'Chat',
        provider: ProviderKind.claudeCode,
        model: model,
        effort: 'high',
        createdAt: now,
        updatedAt: now,
      ),
    ],
  };
  if (discovered) {
    store.modelsByProvider.value = {ProviderKind.claudeCode: _models};
  }
  return store;
}

Conversation _conv(WorkspaceStore store) =>
    store.conversationsByProject.value['p1']!.single;

Future<void> _pumpPicker(
  WidgetTester tester,
  WorkspaceStore store, {
  double width = 1000,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomLeft,
          child: SignalBuilder(
            builder: (_) => ConversationModelPicker(
              store: store,
              conversation: _conv(store),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final width in [1000.0, 360.0]) {
    testWidgets('an earlier version is picked from the submenu, and back '
        '(${width.toInt()} wide)', (tester) async {
      final store = _store();
      await _pumpPicker(tester, store, width: width);

      await tester.tap(find.text('Claude Opus 5.6'));
      await tester.pumpAndSettle();
      // Only the current ones at first.
      expect(find.text('Claude Sonnet 5.6'), findsOneWidget);
      expect(find.text('Claude Opus 5.5'), findsNothing);

      await tester.tap(find.text('Earlier models'));
      await tester.pumpAndSettle();
      final item = tester.getRect(find.text('Claude Opus 5.5'));
      expect(item.left, greaterThanOrEqualTo(0));
      expect(item.right, lessThanOrEqualTo(width));
      await tester.tap(find.text('Claude Opus 5.5'));
      await tester.pumpAndSettle();

      expect(_conv(store).model, 'claude-opus-5-5');
      expect(_conv(store).effort, 'high');
      expect(find.text('Claude Opus 5.5'), findsOneWidget);
      expect(find.text('Earlier models'), findsNothing);

      await tester.tap(find.text('Claude Opus 5.5'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Claude Opus 5.6'));
      await tester.pumpAndSettle();
      expect(_conv(store).model, 'opus');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a chat on a version not in the list shows that version, not '
      'the default', (tester) async {
    final store = _store(model: 'claude-opus-4-1', discovered: false);
    await _pumpPicker(tester, store);
    expect(find.text('claude-opus-4-1'), findsOneWidget);
    expect(find.text('Claude Opus'), findsNothing);
  });

  test('only Claude models are split', () {
    const codex = <ModelOption>[
      (id: 'gpt-6.3-astra', label: 'A', levels: []),
      (id: 'gpt-6.2-astra', label: 'B', levels: []),
    ];
    expect(ProviderKind.codex.splitEarlier(codex).earlier, isEmpty);
    // Antigravity's own Claude models are current there.
    final agy = ProviderKind.antigravity;
    expect(agy.splitEarlier(agy.fallbackModels).earlier, isEmpty);
    // With nothing but full ids, none is hidden away.
    final pinned = _models.sublist(2);
    final split = ProviderKind.claudeCode.splitEarlier(pinned);
    expect(split.current, pinned);
    expect(split.earlier, isEmpty);
  });

  testWidgets('new chats can default to an earlier version', (tester) async {
    final store = _store();
    await store.setDefaultChat(
      const ChatDefault(
        provider: ProviderKind.claudeCode,
        model: 'opus',
        effort: 'high',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DefaultChatSetting(store: store)),
      ),
    );
    await tester.tap(find.text('Claude Opus 5.6'));
    await tester.pumpAndSettle();
    expect(find.text('Earlier models'), findsWidgets);
    await tester.tap(find.text('Claude Opus 5.5').last);
    await tester.pumpAndSettle();
    expect(
      store.defaultChat.value,
      const ChatDefault(
        provider: ProviderKind.claudeCode,
        model: 'claude-opus-5-5',
        effort: 'high',
      ),
    );
  });
}
