import 'package:codefusion/features/conversation/conversation_model_picker.dart';
import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

WorkspaceStore _store({required ProviderKind provider, String? model}) {
  final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
  final now = DateTime.now().toUtc();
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
        title: 'Auto Conv',
        provider: provider,
        model: model,
        effort: 'medium',
        createdAt: now,
        updatedAt: now,
      ),
    ],
  };
  store.selectedConversationId.value = 'c1';
  return store;
}

Future<void> _pump(WidgetTester tester, WorkspaceStore store) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationPanel(store: store, onReviewChanges: () {}),
        ),
      ),
    );

/// The header's "Auto-approve" chip is separate; look only in the picker.
Finder _inPicker(String text) => find.descendant(
  of: find.byType(ConversationModelPicker),
  matching: find.text(text),
);

void main() {
  testWidgets('Auto is in the provider dropdown; choosing it hides model and '
      'effort', (tester) async {
    final store = _store(provider: ProviderKind.claudeCode, model: 'sonnet');
    await _pump(tester, store);
    expect(find.text('Medium'), findsOneWidget);

    // Auto is not a model version.
    await tester.tap(_inPicker('Claude Sonnet 5.5'));
    await tester.pumpAndSettle();
    expect(find.text('Auto'), findsNothing);
    await tester.tap(find.text('Claude Sonnet 5.5').last);
    await tester.pumpAndSettle();

    // It sits with the providers.
    await tester.tap(_inPicker('Claude'));
    await tester.pumpAndSettle();
    expect(find.text('Codex'), findsWidgets);
    await tester.tap(find.text('Auto').last);
    await tester.pumpAndSettle();

    final conv = store.conversationsByProject.value['p1']!.single;
    expect(conv.model, RoutingDecision.autoModelId);
    expect(conv.effort, isNull);
    expect(_inPicker('Auto'), findsOneWidget);
    expect(_inPicker('Claude Sonnet 5.5'), findsNothing);
    expect(find.text('Medium'), findsNothing);
  });

  testWidgets('choosing a provider leaves Auto for its default model', (
    tester,
  ) async {
    final store = _store(
      provider: ProviderKind.claudeCode,
      model: RoutingDecision.autoModelId,
    );
    await _pump(tester, store);
    await tester.tap(_inPicker('Auto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Claude').last);
    await tester.pumpAndSettle();

    final conv = store.conversationsByProject.value['p1']!.single;
    expect(conv.model, isNull);
    expect(_inPicker('Claude Sonnet 5.5'), findsOneWidget);
  });

  testWidgets('the routing decision shows in the conversation before output', (
    tester,
  ) async {
    final store = _store(
      provider: ProviderKind.claudeCode,
      model: RoutingDecision.autoModelId,
    );
    await _pump(tester, store);

    const line = 'Auto → Opus · high (build, tier 3): touches several layers';
    store.handleAgentDelta({
      'conversationId': 'c1',
      'role': 'routing',
      'text': line,
      'done': false,
    });
    store.handleAgentDelta({
      'conversationId': 'c1',
      'role': 'assistant',
      'text': 'Working on it.',
      'done': false,
    });
    await tester.pump();

    final entries = store.messagesByConversation.value['c1']!;
    expect(entries.map((e) => e.role), ['routing', 'assistant']);
    expect(find.text(line), findsOneWidget);
    expect(find.byIcon(Icons.alt_route), findsOneWidget);
  });
}
