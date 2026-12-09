import 'package:codefusion/features/git/changed_files_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

class _PushFakeHostClient extends FakeHostClient {
  _PushFakeHostClient({super.connected});

  final pushedDirs = <String>[];
  String pushOutput = 'Everything up-to-date';
  Object? pushError;

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    if (method == HostMethods.gitPush) {
      pushedDirs.add(payload['executionDir'] as String);
      if (pushError != null) throw pushError!;
      return {'output': pushOutput};
    }
    return super.request(method, payload);
  }
}

void main() {
  Project sampleProject() => Project(
    id: 'p1',
    name: 'App',
    rootPath: '/tmp/app',
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  Future<void> pumpPanel(WidgetTester tester, WorkspaceStore store) async {
    tester.view.physicalSize = const Size(500, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChangedFilesPanel(store: store, onFileSelected: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Push button sends git.push and displays status', (tester) async {
    final host = _PushFakeHostClient();
    final store = WorkspaceStore(host);
    addTearDown(store.dispose);
    store.projects.value = [sampleProject()];
    store.selectedProjectId.value = 'p1';

    await pumpPanel(tester, store);

    await tester.ensureVisible(find.text('Push'));
    await tester.tap(find.text('Push'));
    await tester.pumpAndSettle();

    expect(host.pushedDirs, ['/tmp/app']);
    expect(find.text('Everything up-to-date'), findsOneWidget);
  });

  testWidgets('Push button displays errors from git.push', (tester) async {
    final host = _PushFakeHostClient()
      ..pushError = StateError('git push failed: rejected');
    final store = WorkspaceStore(host);
    addTearDown(store.dispose);
    store.projects.value = [sampleProject()];
    store.selectedProjectId.value = 'p1';

    await pumpPanel(tester, store);

    await tester.ensureVisible(find.text('Push'));
    await tester.tap(find.text('Push'));
    await tester.pumpAndSettle();

    expect(find.textContaining('git push failed: rejected'), findsOneWidget);
  });

  testWidgets('Push button warns when not connected', (tester) async {
    final host = _PushFakeHostClient(connected: false);
    final store = WorkspaceStore(host);
    addTearDown(store.dispose);

    await pumpPanel(tester, store);

    await tester.ensureVisible(find.text('Push'));
    await tester.tap(find.text('Push'));
    await tester.pumpAndSettle();

    expect(host.pushedDirs, isEmpty);
    expect(
      find.text('Connect to Host and select a project first.'),
      findsOneWidget,
    );
  });
}
