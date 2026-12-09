import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_host_client.dart';

void main() {
  late FakeHostClient host;
  late WorkspaceStore store;
  late int beeps;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    host = FakeHostClient();
    store = WorkspaceStore(host);
    beeps = 0;
    store.playDoneSound = () => beeps++;
  });

  Map<String, Object?> delta(String status, {bool done = true}) => {
    'conversationId': 'c1',
    'role': 'assistant',
    'status': status,
    'text': '',
    'done': done,
  };

  test('beeps once when the agent has completely finished', () {
    store.handleAgentDelta(delta('completed'));
    expect(beeps, 1);
  });

  test('stays quiet while the agent is still working', () {
    store.handleAgentDelta(delta('working', done: false));
    // The Host reports `working` at the end of a turn when more waits.
    store.handleAgentDelta(delta('working'));
    expect(beeps, 0);
  });

  test('stays quiet when the turn failed or was stopped', () {
    store.handleAgentDelta(delta('failed'));
    store.handleAgentDelta(delta('idle'));
    expect(beeps, 0);
  });

  test('stays quiet while a message typed here is still queued', () {
    store.enqueueMessage('c1', 'next one');
    store.handleAgentDelta(delta('completed'));
    expect(beeps, 0);
  });

  test('can be turned off, and the choice is remembered', () async {
    await store.setBeepWhenDone(false);
    store.handleAgentDelta(delta('completed'));
    expect(beeps, 0);

    final restarted = WorkspaceStore(host);
    await restarted.loadPreferences();
    expect(restarted.beepWhenDone.value, isFalse);

    await store.setBeepWhenDone(true);
    final again = WorkspaceStore(host);
    await again.loadPreferences();
    expect(again.beepWhenDone.value, isTrue);
  });
}
