import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/default_chat_setting.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_host_client.dart';

void main() {
  late FakeHostClient host;
  late WorkspaceStore store;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    host = FakeHostClient();
    store = WorkspaceStore(host);
  });

  tearDown(() => store.dispose());

  group('ChatDefault serialization', () {
    test('encodes and decodes provider, model and effort', () {
      const pick = ChatDefault(
        provider: ProviderKind.claudeCode,
        model: 'opus',
        effort: 'high',
      );
      expect(ChatDefault.decode(pick.encode()), pick);
    });

    test('encodes and decodes without effort and in Auto mode', () {
      const noEffort = ChatDefault(
        provider: ProviderKind.openCode,
        model: 'google/gemini-4-argon',
      );
      expect(ChatDefault.decode(noEffort.encode()), noEffort);

      const auto = ChatDefault(
        provider: ProviderKind.claudeCode,
        model: RoutingDecision.autoModelId,
      );
      expect(ChatDefault.decode(auto.encode()), auto);
    });

    test('returns null for missing or unreadable saved values', () {
      expect(ChatDefault.decode(null), isNull);
      expect(ChatDefault.decode(''), isNull);
      expect(ChatDefault.decode('claudeCode|'), isNull);
      expect(ChatDefault.decode('unknownProvider|opus|high'), isNull);
    });
  });

  group('WorkspaceStore defaultChat', () {
    test('persists across restarts and can be cleared', () async {
      const opus = ChatDefault(
        provider: ProviderKind.claudeCode,
        model: 'opus',
        effort: 'high',
      );
      await store.setDefaultChat(opus);

      final restarted = WorkspaceStore(host);
      addTearDown(restarted.dispose);
      await restarted.loadPreferences();
      expect(restarted.defaultChat.value, opus);

      await store.setDefaultChat(null);
      final cleared = WorkspaceStore(host);
      addTearDown(cleared.dispose);
      await cleared.loadPreferences();
      expect(cleared.defaultChat.value, isNull);
    });

    test(
      'new conversations use the saved default provider, model and effort',
      () async {
        await store.setDefaultChat(
          const ChatDefault(
            provider: ProviderKind.claudeCode,
            model: 'opus',
            effort: 'high',
          ),
        );

        final conv = await store.createConversation(
          projectId: 'p1',
          title: 'New Conversation',
          provider: ProviderKind.codex,
        );

        expect(conv.provider, ProviderKind.claudeCode);
        expect(conv.model, 'opus');
        expect(conv.effort, 'high');
        expect(host.createdConversations.single.model, 'opus');
        expect(host.renamed, isEmpty);
      },
    );

    test(
      'falls back to updateConversation when an older Host ignores model',
      () async {
        host.ignoreCreateModel = true;
        await store.setDefaultChat(
          const ChatDefault(
            provider: ProviderKind.claudeCode,
            model: 'opus',
            effort: 'medium',
          ),
        );

        final conv = await store.createConversation(
          projectId: 'p1',
          title: 'New Conversation',
        );

        expect(conv.model, 'opus');
        expect(conv.effort, 'medium');
        expect(host.renamed, hasLength(1));
        expect(host.renamed.single.model, 'opus');
      },
    );

    test(
      'without a default, new conversations keep the requested provider',
      () async {
        final conv = await store.createConversation(
          projectId: 'p1',
          title: 'New Conversation',
          provider: ProviderKind.codex,
        );

        expect(conv.provider, ProviderKind.codex);
        expect(conv.model, isNull);
        expect(conv.effort, isNull);
      },
    );
  });

  group('DefaultChatSetting widget', () {
    Future<void> pump(WidgetTester tester, {double width = 480}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: DefaultChatSetting(store: store),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('starts Claude on Opus; the user can pick Sonnet and High', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Match current chat'), findsOneWidget);
      expect(find.text('Default model'), findsNothing);

      await tester.tap(find.text('Match current chat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Claude').last);
      await tester.pumpAndSettle();

      expect(
        store.defaultChat.value,
        const ChatDefault(
          provider: ProviderKind.claudeCode,
          model: 'opus',
          effort: 'medium',
        ),
      );
      expect(find.text('Default model'), findsOneWidget);
      expect(find.text('Effort'), findsOneWidget);

      await tester.tap(find.text('Claude Opus 5.5'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Claude Sonnet 5.5').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Medium'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('High').last);
      await tester.pumpAndSettle();

      expect(
        store.defaultChat.value,
        const ChatDefault(
          provider: ProviderKind.claudeCode,
          model: 'sonnet',
          effort: 'high',
        ),
      );
    });

    testWidgets('supports Auto and clearing back to Match current chat', (
      tester,
    ) async {
      await pump(tester);

      await tester.tap(find.text('Match current chat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Auto').last);
      await tester.pumpAndSettle();

      expect(
        store.defaultChat.value,
        const ChatDefault(
          provider: ProviderKind.claudeCode,
          model: RoutingDecision.autoModelId,
        ),
      );
      expect(find.text('Default model'), findsNothing);

      await tester.tap(find.text('Auto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Match current chat').last);
      await tester.pumpAndSettle();

      expect(store.defaultChat.value, isNull);
    });

    testWidgets('fits on a narrow 320 px phone screen without overflow', (
      tester,
    ) async {
      await store.setDefaultChat(
        const ChatDefault(
          provider: ProviderKind.claudeCode,
          model: 'opus',
          effort: 'medium',
        ),
      );
      await pump(tester, width: 320);

      expect(find.text('Claude'), findsOneWidget);
      expect(find.text('Claude Opus 5.5'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
