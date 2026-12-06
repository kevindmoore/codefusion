import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/home/state/workspace_sync_events.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';

HostEnvelope _event(String method, Map<String, Object?> payload) =>
    HostEnvelope(
      type: HostEnvelopeType.event,
      method: method,
      payload: payload,
    );

void main() {
  final now = DateTime.utc(2026, 12, 2);
  Conversation conv(String id, {String title = 'Chat'}) => Conversation(
    id: id,
    projectId: 'p1',
    title: title,
    createdAt: now,
    updatedAt: now,
  );

  late WorkspaceStore store;
  setUp(() {
    store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    store.projects.value = [
      Project(
        id: 'p1',
        name: 'One',
        rootPath: '/tmp/one',
        createdAt: now,
        updatedAt: now,
      ),
    ];
    store.conversationsByProject.value = {
      'p1': [conv('c1', title: 'Existing')],
    };
    store.selectedConversationId.value = 'c1';
  });

  test('a conversation created on another device appears once', () {
    final created = _event(HostMethods.eventConversationUpdated, {
      'conversation': conv('c2', title: 'From phone').toJson(),
    });

    expect(store.applySyncEvent(created), isTrue);
    expect(store.applySyncEvent(created), isTrue);

    final ids = store.conversationsByProject.value['p1']!.map((c) => c.id);
    expect(ids, ['c1', 'c2']);
    // Another device's activity must not steal this device's selection.
    expect(store.selectedConversationId.value, 'c1');
  });

  test('local create and its echoed event do not duplicate', () {
    store.upsertConversation(conv('c3'));
    store.applySyncEvent(
      _event(HostMethods.eventConversationUpdated, {
        'conversation': conv('c3').toJson(),
      }),
    );
    final ids = store.conversationsByProject.value['p1']!.map((c) => c.id);
    expect(ids.where((id) => id == 'c3'), hasLength(1));
  });

  test('remote rename applies but keeps the live turn status', () {
    store.upsertConversation(
      conv('c1').copyWith(status: ConversationStatus.working),
    );
    store.applySyncEvent(
      _event(HostMethods.eventConversationUpdated, {
        'conversation': conv('c1', title: 'Renamed').toJson(),
      }),
    );
    final c1 = store.conversationsByProject.value['p1']!.single;
    expect(c1.title, 'Renamed');
    expect(c1.status, ConversationStatus.working);
  });

  test('remote delete removes the conversation and moves selection', () {
    store.upsertConversation(conv('c2'));
    store.applySyncEvent(
      _event(HostMethods.eventConversationDeleted, {'id': 'c1'}),
    );
    final ids = store.conversationsByProject.value['p1']!.map((c) => c.id);
    expect(ids, ['c2']);
    expect(store.selectedConversationId.value, 'c2');
  });

  test('project add, rename and removal sync', () {
    final added = Project(
      id: 'p2',
      name: 'Two',
      rootPath: '/tmp/two',
      createdAt: now,
      updatedAt: now,
    );
    store.applySyncEvent(
      _event(HostMethods.eventProjectUpdated, {'project': added.toJson()}),
    );
    store.applySyncEvent(
      _event(HostMethods.eventProjectUpdated, {
        'project': added.copyWith(name: 'Two (renamed)').toJson(),
      }),
    );
    expect(store.projects.value.map((p) => p.name), ['One', 'Two (renamed)']);

    store.applySyncEvent(_event(HostMethods.eventProjectRemoved, {'id': 'p2'}));
    expect(store.projects.value.map((p) => p.id), ['p1']);
  });

  test('only user opens and creates ask the phone to show Chat', () async {
    // Automatic reselection (startup, project switch, remote delete) must
    // not pull the phone off the panel the user is on.
    await store.selectConversation('c1');
    store.upsertConversation(conv('c2'));
    store.applySyncEvent(
      _event(HostMethods.eventConversationDeleted, {'id': 'c1'}),
    );
    expect(store.conversationOpenRequests.value, 0);

    await store.openConversation('c2');
    expect(store.conversationOpenRequests.value, 1);
    await store.createConversation(projectId: 'p1', title: 'New');
    expect(store.conversationOpenRequests.value, 2);
  });

  test('unrelated events are left to the other handlers', () {
    expect(
      store.applySyncEvent(_event(HostMethods.eventRunnerLog, const {})),
      isFalse,
    );
  });
}
