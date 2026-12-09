import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/main.dart' as app;
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// On a simulator, against a real Host and the real Antigravity CLI: the
/// second message in an Antigravity chat resumes its session, and the
/// session's replayed history must not be appended under the new question.
///
/// Use a separate test Host so real chats are untouched, e.g.
///   CODEFUSION_DATA_DIR=$PWD/build/sim_replay_test/data
///   CODEFUSION_HOST_LOG=$PWD/build/sim_replay_test/data/host.log
///   CODEFUSION_HOST_PORT=7431 CODEFUSION_HOST_TOKEN=simtest-token-0123456789
///   dart services/host/bin/codefusion_host.dart --no-login-path
/// (The token must be at least 16 characters.)
///   flutter test integration_test/acp_replay_test.dart -d `SIMULATOR` \
///     --dart-define=CF_HOST_URL=ws://127.0.0.1:7431 \
///     --dart-define=CF_HOST_TOKEN=simtest-token-0123456789 \
///     --dart-define=CF_PROJECT_DIR=`absolute path to a git folder`
///
/// Prints `STEP:<name>` for `tool/sim_smoke/shoot.sh` screenshots.
const _token = String.fromEnvironment('CF_HOST_TOKEN');
const _hostUrl = String.fromEnvironment('CF_HOST_URL');
const _projectDir = String.fromEnvironment('CF_PROJECT_DIR');

Future<void> _settle(WidgetTester tester, [int ms = 1500]) async {
  for (var waited = 0; waited < ms; waited += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _step(WidgetTester tester, String name) async {
  // ignore: avoid_print
  print('STEP:$name');
  await _settle(tester, 2500);
}

/// Pumps until [done] or [seconds] pass.
Future<void> _waitFor(
  WidgetTester tester,
  bool Function() done, {
  int seconds = 240,
}) async {
  for (var i = 0; i < seconds * 10 && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _send(WidgetTester tester, String text) async {
  final box = find.widgetWithText(TextField, 'Assign development work...');
  // Tap first, as a person would: after a send the phone composer lets go
  // of focus, and typing without a tap would not reach the box.
  await tester.tap(box);
  await _settle(tester, 500);
  await tester.enterText(box, text);
  await _settle(tester, 500);
  expect(tester.widget<TextField>(box).controller?.text, text);
  await tester.tap(find.byTooltip('Send'));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Antigravity: a resumed turn shows the question, not a replay', (
    tester,
  ) async {
    expect(_hostUrl, isNotEmpty, reason: 'pass --dart-define=CF_HOST_URL');
    expect(_projectDir, isNotEmpty, reason: 'pass CF_PROJECT_DIR');
    await (await SharedPreferences.getInstance()).clear();
    await HostEndpointService.defaultSecureStorage.deleteAll();

    await app.main();
    await _settle(tester, 4000);
    if (find.text('Allow').evaluate().isNotEmpty) {
      await tester.tap(find.text('Allow').first);
      await _settle(tester);
    }

    await tester.tap(find.text('Enter address instead'));
    await _settle(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Host URL'),
      _hostUrl,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Access token'),
      _token,
    );
    await tester.tap(find.text('Save & Connect'));
    await _settle(tester, 6000);

    final store = getIt<WorkspaceStore>();
    expect(store.isConnected.value, isTrue, reason: '${store.connectionError}');

    await store.addProject(_projectDir, name: 'Replay Test');
    final project = store.projects.value.firstWhere(
      (p) => p.rootPath == _projectDir,
    );
    await store.selectProject(project.id);
    final conv = await store.createConversation(
      projectId: project.id,
      title: 'Replay check',
      provider: ProviderKind.antigravity,
    );
    await store.openConversation(conv.id);
    await _settle(tester, 2000);
    await tester.tap(find.text('Chat'));
    await _settle(tester);
    await _step(tester, '01_new_antigravity_chat');

    bool idle() => !store.isConversationBusy(conv.id);
    List<String> transcript() => [
      for (final e in store.messagesByConversation.value[conv.id] ?? const [])
        '${e.role}: ${e.text}',
    ];

    // Turn 1 creates the Antigravity session.
    await _send(
      tester,
      'Reply with exactly: FIRST ANSWER ALPHA. Use no tools.',
    );
    await _step(tester, '02_first_question_sent');
    await _waitFor(tester, idle);
    await _step(tester, '03_first_answer');
    expect(
      store.conversationById(conv.id)?.nativeSessionId,
      isNotNull,
      reason: 'turn 1 should have bound an Antigravity session',
    );
    final firstAnswers = transcript()
        .where(
          (t) => t.contains('FIRST ANSWER ALPHA') && t.startsWith('assistant'),
        )
        .length;

    // Turn 2 resumes it: session/load replays turn 1.
    await _send(
      tester,
      'Reply with exactly: SECOND ANSWER BRAVO. Use no tools.',
    );
    await tester.pump(const Duration(milliseconds: 200));
    // The question is the newest entry and "thinking" sits right under it.
    expect(transcript().last, startsWith('user: Reply with exactly: SECOND'));
    expect(find.text('Agent is thinking and working...'), findsOneWidget);
    await _step(tester, '04_second_question_and_thinking');

    // The replay window: session/load runs in the first seconds.
    await _settle(tester, 8000);
    await _step(tester, '05_second_turn_after_8s');
    final afterQuestion = transcript().skipWhile(
      (t) => !t.startsWith('user: Reply with exactly: SECOND'),
    );
    expect(
      afterQuestion.where((t) => t.contains('FIRST ANSWER ALPHA')),
      isEmpty,
      reason: 'turn 1 was replayed under the new question:\n$afterQuestion',
    );

    await _waitFor(tester, idle);
    await _step(tester, '06_second_answer');
    final all = transcript();
    // ignore: avoid_print
    print('TRANSCRIPT:\n${all.join('\n---\n')}');
    expect(all.last, contains('SECOND ANSWER BRAVO'));
    expect(
      all
          .where(
            (t) =>
                t.contains('FIRST ANSWER ALPHA') && t.startsWith('assistant'),
          )
          .length,
      firstAnswers,
      reason: 'the first answer was stored again',
    );
  });
}
