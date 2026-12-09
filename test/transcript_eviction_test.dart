import 'package:codefusion/features/home/state/viewed_conversations.dart';
import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/home/state/workspace_sync_events.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_host_client.dart';

Conversation _conv(String id, {ConversationStatus? status}) => Conversation(
  id: id,
  projectId: 'p1',
  title: id,
  status: status ?? ConversationStatus.idle,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

ConversationMessage _saved(String cid) => ConversationMessage(
  id: 'm-$cid',
  conversationId: cid,
  role: 'user',
  text: 'hello $cid',
  createdAt: DateTime.utc(2026),
);

void main() {
  const total = 30;
  final ids = [for (var i = 0; i < total; i++) 'c$i'];

  ({FakeHostClient host, WorkspaceStore store}) setUp({
    Map<String, ConversationStatus> statuses = const {},
  }) {
    final host = FakeHostClient()
      ..history = {
        for (final id in ids) id: [_saved(id)],
      };
    final store = WorkspaceStore(host);
    store.conversationsByProject.value = {
      'p1': [for (final id in ids) _conv(id, status: statuses[id])],
    };
    store.selectedProjectId.value = 'p1';
    return (host: host, store: store);
  }

  test('only recent, selected and busy transcripts stay in memory', () async {
    final (:host, :store) = setUp(statuses: {'c0': ConversationStatus.working});
    // c1 has a message waiting behind the Host coming back.
    store.enqueueMessage('c1', 'later');
    for (final id in ids) {
      await store.selectConversation(id);
    }
    final kept = store.messagesByConversation.value.keys.toSet();
    final recent = ids.sublist(total - ViewedConversations.defaultCapacity);
    expect(kept, {...recent, 'c0', 'c1'});
    expect(kept, contains('c${total - 1}')); // The selected one.
    expect(host.isConnected, isTrue);
    store.dispose();
  });

  test('an evicted transcript reloads from the Host when reopened', () async {
    final (:host, :store) = setUp();
    for (final id in ids) {
      await store.selectConversation(id);
    }
    expect(store.messagesByConversation.value.containsKey('c2'), isFalse);

    await store.openConversation('c2');
    expect(store.messagesByConversation.value['c2']!.single.text, 'hello c2');
    store.dispose();
  });

  test('a deleted conversation drops its transcript and the next chat '
      'that takes its place loads', () async {
    final (:host, :store) = setUp();
    for (final id in ids) {
      await store.selectConversation(id);
    }
    // c0 fell out of memory; deleting the selected chat moves to it.
    await store.selectConversation('c${total - 1}');
    store.conversationsByProject.value = {
      'p1': [_conv('c0'), _conv('c${total - 1}')],
    };
    store.removeConversation('c${total - 1}');
    await pumpEventQueue();

    expect(store.selectedConversationId.value, 'c0');
    expect(store.messagesByConversation.value['c0']!.single.text, 'hello c0');
    expect(
      store.messagesByConversation.value.containsKey('c${total - 1}'),
      isFalse,
    );
    store.dispose();
  });
}
