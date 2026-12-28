import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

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
    'p1': [
      Conversation(
        id: 'c1',
        projectId: 'p1',
        title: 'Chat',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    ],
  };
  store.selectedConversationId.value = 'c1';
  return store;
}

void main() {
  group('isForcedRecursiveRemove', () {
    test('finds rm -rf in its many spellings', () {
      for (final command in [
        'rm -rf build',
        'rm -fr build',
        'rm -Rf build',
        'rm -r -f build',
        'rm --recursive --force build',
        'rm -rfv build',
        '/bin/rm -rf build',
        'sudo rm -rf /opt/x',
        'cd lib && rm -rf gen',
        'ls; rm -rf tmp',
        'find . -name "*.g.dart" | xargs rm -rf',
        'find . -type d -exec rm -rf {} +',
        'sh -c "rm -rf out"',
        'echo \$(rm -rf x)',
        'rm \\\n  -rf build',
        'rm -r \\\r\n  -f build',
        'sleep 1 &rm -rf build',
        'rm -r build 2>&1 -f',
        'rm -r build &>/dev/null -f',
      ]) {
        expect(isForcedRecursiveRemove(command), isTrue, reason: command);
      }
    });

    test('leaves other commands alone', () {
      for (final command in [
        'cat lib/main.dart',
        'rm build/a.txt',
        'rm -f build/a.txt',
        'rm -r build',
        'rm -- -rf',
        'git rm -r --cached x',
        'grep -rf patterns.txt lib',
        'echo rm',
        'npm run format',
        'rm -r build & grep -f patterns.txt lib',
      ]) {
        expect(isForcedRecursiveRemove(command), isFalse, reason: command);
      }
    });
  });

  group('danger mode', () {
    void request(FakeHostClient host, String id, String command) =>
        host.emit(HostMethods.eventPermissionRequested, {
          'requestId': id,
          'conversationId': 'c1',
          'toolName': 'Bash',
          'description': '{"command":${_json(command)}}',
        });

    testWidgets(
      'approves commands in its project but still asks about rm -rf',
      (tester) async {
        final host = FakeHostClient();
        final store = _store(host);
        await store.connect();
        await store.setDangerMode('p1', true);

        request(host, 'cat', 'cat lib/main.dart');
        request(host, 'grep', 'grep -rn TODO lib');
        request(host, 'rm', 'cd build && rm -rf ios');
        await tester.pump(const Duration(milliseconds: 10));

        expect(
          [for (final r in host.permissionResponses) r.requestId],
          ['cat', 'grep'],
        );
        expect(
          [for (final p in store.pendingPermissions.value) p.requestId],
          ['rm'],
        );
      },
    );

    testWidgets('only applies to the project it was turned on in', (
      tester,
    ) async {
      final host = FakeHostClient();
      final store = _store(host);
      await store.connect();
      await store.setDangerMode('other', true);

      request(host, 'cat', 'cat lib/main.dart');
      await tester.pump(const Duration(milliseconds: 10));

      expect(host.permissionResponses, isEmpty);
      expect(store.pendingPermissions.value, hasLength(1));
    });

    test('turning it on approves waiting prompts except rm -rf', () async {
      final host = FakeHostClient();
      final store = _store(host);
      store.pendingPermissions.value = const [
        PendingPermission(
          requestId: 'ls',
          conversationId: 'c1',
          toolName: 'Bash',
          description: '{"command":"ls -la"}',
        ),
        PendingPermission(
          requestId: 'rm',
          conversationId: 'c1',
          toolName: 'Bash',
          description: '{"command":"rm -rf .dart_tool"}',
        ),
      ];

      await store.setDangerMode('p1', true);

      expect([for (final r in host.permissionResponses) r.requestId], ['ls']);
      expect(
        [for (final p in store.pendingPermissions.value) p.requestId],
        ['rm'],
      );
    });

    testWidgets('the chip is labelled Danger mode and turns it on', (
      tester,
    ) async {
      final store = _store(FakeHostClient());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConversationPanel(store: store, onReviewChanges: () {}),
          ),
        ),
      );

      await tester.tap(find.text('Danger mode'));
      await tester.pump();
      expect(store.dangerProjects.ids.value, {'p1'});
    });
  });
}

String _json(String s) =>
    '"${s.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
