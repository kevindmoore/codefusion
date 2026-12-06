import 'dart:typed_data';

import 'package:codefusion/features/conversation/attachment_resolver.dart';
import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

Conversation _conv(String id) => Conversation(
  id: id,
  projectId: 'p1',
  title: 'Chat $id',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

WorkspaceStore _store(FakeHostClient host) {
  final store = WorkspaceStore(host);
  store.projects.value = [
    Project(
      id: 'p1',
      name: 'Demo',
      rootPath: '/tmp/demo',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
  ];
  store.selectedProjectId.value = 'p1';
  store.conversationsByProject.value = {
    'p1': [_conv('c1'), _conv('c2')],
  };
  store.selectedConversationId.value = 'c1';
  return store;
}

Future<void> _pump(
  WidgetTester tester,
  WorkspaceStore store, {
  AttachmentResolver? attachments,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ConversationPanel(
          store: store,
          onReviewChanges: () {},
          attachments: attachments,
          pickFile: () async => XFile.fromData(
            Uint8List(3),
            name: 'notes.txt',
            path: '/tmp/notes.txt',
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a failed send says so and gives the text back', (tester) async {
    final host = FakeHostClient()..sendError = StateError('socket closed');
    final store = _store(host);
    await _pump(tester, store);

    await tester.enterText(find.byType(TextField), 'please fix it');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not send the message'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'please fix it'), findsOneWidget);
    expect(store.messagesByConversation.value['c1'] ?? const [], isEmpty);
  });

  testWidgets('sending offline queues the message and says so', (tester) async {
    final host = FakeHostClient(connected: false);
    final store = _store(host);
    await _pump(tester, store);

    await tester.enterText(find.byType(TextField), 'later please');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();

    expect(store.queuedMessages('c1'), ['later please']);
    expect(find.text('Queued: later please'), findsOneWidget);
    expect(find.textContaining('Not connected to the Host'), findsOneWidget);
  });

  testWidgets('drafts and attachments stay with their own chat', (
    tester,
  ) async {
    final store = _store(FakeHostClient());
    await _pump(
      tester,
      store,
      attachments: AttachmentResolver(
        uploadFiles: false,
        upload: ({
          required conversationId,
          required fileName,
          required bytes,
        }) => fail('no upload'),
      ),
    );

    await tester.enterText(find.byType(TextField), 'draft for one');
    await tester.tap(find.byTooltip('Attach File'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'notes.txt'), findsOneWidget);

    store.selectedConversationId.value = 'c2';
    await tester.pumpAndSettle();
    expect(find.text('draft for one'), findsNothing);
    expect(find.widgetWithText(InputChip, 'notes.txt'), findsNothing);

    store.selectedConversationId.value = 'c1';
    await tester.pumpAndSettle();
    expect(find.text('draft for one'), findsOneWidget);
    expect(find.widgetWithText(InputChip, 'notes.txt'), findsOneWidget);
  });

  testWidgets('a streaming reply does not pull a reader back down', (
    tester,
  ) async {
    final store = _store(FakeHostClient());
    store.messagesByConversation.value = {
      'c1': [
        for (var i = 0; i < 60; i++)
          ChatEntry(id: 'm$i', role: 'assistant', text: 'Line $i\n' * 3),
        const ChatEntry(
          id: 'live',
          role: 'assistant',
          text: 'Streaming',
          isStreaming: true,
        ),
      ],
    };
    await _pump(tester, store);
    await tester.pumpAndSettle();

    final list = tester.state<ScrollableState>(find.byType(Scrollable).first);
    list.position.jumpTo(600);
    await tester.pump();

    final entries = [...store.messagesByConversation.value['c1']!];
    entries[entries.length - 1] = const ChatEntry(
      id: 'live',
      role: 'assistant',
      text: 'Streaming more tokens',
      isStreaming: true,
    );
    store.messagesByConversation.value = {'c1': entries};
    await tester.pumpAndSettle();
    expect(list.position.pixels, 600);

    // A new message still brings the view to it.
    store.messagesByConversation.value = {
      'c1': [...entries, const ChatEntry(id: 'u', role: 'user', text: 'next')],
    };
    await tester.pumpAndSettle();
    expect(list.position.pixels, 0);
  });
}
