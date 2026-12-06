import 'dart:async';

import 'package:codefusion/features/conversation/attachment_resolver.dart';
import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

const _phonePath =
    '/data/user/0/com.mastertechsoftware.codefusion/cache/x/Screenshot.jpg';
const _hostPath = '/Users/me/.codefusion/attachments/c1/1/Screenshot.jpg';

XFile _picked([int size = 3]) =>
    XFile.fromData(Uint8List(size), name: 'Screenshot.jpg', path: _phonePath);

void _onDesktop() {
  debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
}

WorkspaceStore _store() {
  final store = WorkspaceStore(FakeHostClient());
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
        title: 'Test Conv',
        provider: ProviderKind.claudeCode,
        model: 'sonnet',
        effort: 'medium',
        createdAt: now,
        updatedAt: now,
      ),
    ],
  };
  store.selectedConversationId.value = 'c1';
  return store;
}

void main() {
  group('AttachmentResolver', () {
    test('a phone uploads the file and uses the Host path', () async {
      String? sentConv;
      List<int>? sentBytes;
      final resolver = AttachmentResolver(
        uploadFiles: true,
        upload: ({required conversationId, required fileName, required bytes}) {
          sentConv = conversationId;
          sentBytes = bytes;
          expect(fileName, 'Screenshot.jpg');
          return Future.value(_hostPath);
        },
      );
      final path = await resolver.hostPath(_picked(), conversationId: 'c1');
      expect(path, _hostPath);
      expect(sentConv, 'c1');
      expect(sentBytes, hasLength(3));
    });

    test('the desktop app keeps the local path and uploads nothing', () async {
      final resolver = AttachmentResolver(
        uploadFiles: false,
        upload: ({
          required conversationId,
          required fileName,
          required bytes,
        }) => fail('desktop must not upload'),
      );
      expect(
        await resolver.hostPath(_picked(), conversationId: 'c1'),
        _phonePath,
      );
    });

    test('a desktop app talking to a Host elsewhere uploads', () async {
      _onDesktop();
      var uploaded = false;
      final resolver = AttachmentResolver(
        hostUri: () => Uri.parse('wss://studio-mac.example.com/ws'),
        upload: ({required conversationId, required fileName, required bytes}) {
          uploaded = true;
          return Future.value(_hostPath);
        },
      );
      expect(
        await resolver.hostPath(_picked(), conversationId: 'c1'),
        _hostPath,
      );
      expect(uploaded, isTrue);
    });

    test('a desktop app on the Host machine keeps the local path', () async {
      _onDesktop();
      final resolver = AttachmentResolver(
        hostUri: () => Uri.parse('ws://127.0.0.1:47321/ws'),
        upload: ({
          required conversationId,
          required fileName,
          required bytes,
        }) => fail('a loopback Host must not get an upload'),
      );
      expect(
        await resolver.hostPath(_picked(), conversationId: 'c1'),
        _phonePath,
      );
    });

    test('a file over the limit is refused before upload', () async {
      final resolver = AttachmentResolver(
        uploadFiles: true,
        upload: ({
          required conversationId,
          required fileName,
          required bytes,
        }) => fail('must not upload an oversized file'),
      );
      await expectLater(
        resolver.hostPath(
          _picked(AttachmentResolver.maxBytes + 1),
          conversationId: 'c1',
        ),
        throwsA(isA<AttachmentTooLarge>()),
      );
    });
  });

  testWidgets('phone attachment: the sent message names the Host path', (
    tester,
  ) async {
    final store = _store();
    final upload = Completer<String>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationPanel(
            store: store,
            onReviewChanges: () {},
            pickFile: () async => _picked(),
            attachments: AttachmentResolver(
              uploadFiles: true,
              upload: ({
                required conversationId,
                required fileName,
                required bytes,
              }) => upload.future,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Attach File'));
    await tester.pump();
    // While uploading, the button spins and sending is held back.
    expect(find.byTooltip('Uploading…'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'what is wrong here?');
    await tester.tap(find.text('Send'));
    await tester.pump();
    expect(store.messagesByConversation.value['c1'], isNull);
    expect(find.text('Wait for the attachment to upload'), findsOneWidget);

    upload.complete(_hostPath);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Attach File'), findsOneWidget);
    expect(find.text('Screenshot.jpg'), findsOneWidget);

    // The "wait" snackbar sits over the Send button; clear it first.
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send'));
    await tester.pump();
    final sent = store.messagesByConversation.value['c1']!.single.text;
    expect(sent, contains('@$_hostPath'));
    expect(sent, isNot(contains('/data/user/0')));
  });

  testWidgets('a failed upload says so and attaches nothing', (tester) async {
    final store = _store();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationPanel(
            store: store,
            onReviewChanges: () {},
            pickFile: () async => _picked(),
            attachments: AttachmentResolver(
              uploadFiles: true,
              upload: ({
                required conversationId,
                required fileName,
                required bytes,
              }) => Future.error(StateError('Host offline')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Attach File'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Could not attach Screenshot.jpg'),
      findsOneWidget,
    );
    expect(find.byType(InputChip), findsNothing);
  });
}
