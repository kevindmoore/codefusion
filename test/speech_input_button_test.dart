import 'package:codefusion/features/conversation/conversation_composer.dart';
import 'package:codefusion/features/conversation/speech_input_button.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSpeech implements SpeechEngine {
  _FakeSpeech({this.available = true, this.blocked});

  final bool available;
  final String? blocked;
  int inits = 0;
  int stops = 0;
  int listens = 0;
  void Function(String status)? onStatus;
  void Function(String error)? onError;
  void Function(String words, bool isFinal)? onWords;

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String error) onError,
  }) async {
    inits++;
    if (blocked != null) throw SpeechBlocked(blocked!);
    this.onStatus = onStatus;
    this.onError = onError;
    return available;
  }

  @override
  Future<void> listen(void Function(String words, bool isFinal) onWords) async {
    listens++;
    this.onWords = onWords;
  }

  @override
  Future<void> stop() async => stops++;
}

void main() {
  late TextEditingController controller;

  setUp(() => controller = TextEditingController());
  tearDown(() => controller.dispose());

  Future<void> pumpComposer(WidgetTester tester, SpeechEngine engine) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConversationComposer(
              controller: controller,
              attachedPaths: const [],
              pickers: const SizedBox.shrink(),
              onAttach: () {},
              onRemoveAttachment: (_) {},
              onSubmit: () {},
              speechEngine: engine,
            ),
          ),
        ),
      );

  final mic = find.byKey(const ValueKey('composer-speech'));

  testWidgets('mic sits at the far right of the text field', (tester) async {
    await pumpComposer(tester, _FakeSpeech());
    final field = tester.getRect(find.byType(TextField));
    final button = tester.getRect(mic);
    expect(button.left, greaterThanOrEqualTo(field.right));
    expect(find.byTooltip('Speak'), findsOneWidget);
  });

  testWidgets('spoken words go into the field after typed text', (
    tester,
  ) async {
    final speech = _FakeSpeech();
    await pumpComposer(tester, speech);
    controller.text = 'Please';

    await tester.tap(mic);
    await tester.pump();
    expect(find.byTooltip('Stop dictation'), findsOneWidget);
    expect(find.byIcon(Icons.mic), findsOneWidget);

    speech.onWords!('fix the', false);
    await tester.pump();
    expect(controller.text, 'Please fix the');

    speech.onWords!('fix the build', true);
    await tester.pump();
    expect(controller.text, 'Please fix the build');
    expect(controller.selection.baseOffset, controller.text.length);
    await tester.tap(mic);
    await tester.pump();
  });

  const pause = Duration(milliseconds: 300);

  testWidgets('it listens through pauses, however many', (tester) async {
    final speech = _FakeSpeech();
    await pumpComposer(tester, speech);
    await tester.tap(mic);
    await tester.pump();

    // The phone ends the session before anything is said.
    for (var i = 0; i < 10; i++) {
      speech.onStatus!('notListening');
      speech.onStatus!('done');
      speech.onError!('error_speech_timeout');
      await tester.pump(pause);
    }
    expect(speech.listens, 11);
    expect(find.byTooltip('Stop dictation'), findsOneWidget);

    // Then between two sentences.
    speech.onWords!('fix the build', true);
    speech.onStatus!('done');
    await tester.pump(pause);
    speech.onWords!('then run', false);
    speech.onWords!('then run the tests', true);
    expect(controller.text, 'fix the build then run the tests');
    await tester.pump(pause);
    expect(find.byTooltip('Stop dictation'), findsOneWidget);

    await tester.tap(mic);
    await tester.pump(pause);
    expect(find.byTooltip('Speak'), findsOneWidget);
    expect(speech.listens, 13);
  });

  testWidgets('typing stops it, and late words are dropped', (tester) async {
    final speech = _FakeSpeech();
    await pumpComposer(tester, speech);
    await tester.tap(mic);
    await tester.pump();
    speech.onWords!('fix it', false);
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'fix it!');
    await tester.pump();
    expect(find.byTooltip('Speak'), findsOneWidget);
    expect(speech.stops, 1);
    speech.onWords!('fix it now', true);
    speech.onStatus!('done');
    await tester.pump(pause);
    expect(controller.text, 'fix it!');
    expect(speech.listens, 1);
  });

  testWidgets('sending stops it, and the box stays empty', (tester) async {
    final speech = _FakeSpeech();
    await pumpComposer(tester, speech);
    await tester.tap(mic);
    await tester.pump();
    speech.onWords!('fix it', false);
    await tester.pump();
    controller.clear(); // what Send and Queue do first
    await tester.pump();
    expect(find.byTooltip('Speak'), findsOneWidget);
    speech.onWords!('fix it now', true);
    await tester.pump(pause);
    expect(controller.text, isEmpty);
    expect(speech.listens, 1);
  });

  testWidgets('leaving the app stops it', (tester) async {
    final speech = _FakeSpeech();
    await pumpComposer(tester, speech);
    await tester.tap(mic);
    await tester.pump();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(speech.stops, 1);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(pause);
    expect(find.byTooltip('Speak'), findsOneWidget);
    expect(speech.listens, 1);
  });

  testWidgets('hiding the desktop window stops it', (tester) async {
    final speech = _FakeSpeech();
    await pumpComposer(tester, speech);
    await tester.tap(mic);
    await tester.pump();
    // Another window in front is not hidden.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(speech.stops, 0);
    // A desktop never goes on to paused.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(speech.stops, 1);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(pause);
    expect(find.byTooltip('Speak'), findsOneWidget);
    expect(speech.listens, 1);
  });

  testWidgets('a recognizer that keeps failing stops and says so', (
    tester,
  ) async {
    final speech = _FakeSpeech();
    await pumpComposer(tester, speech);
    await tester.tap(mic);
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      speech.onStatus!('done');
      speech.onError!('error_network');
      await tester.pump(pause);
    }
    expect(find.byTooltip('Speak'), findsOneWidget);
    expect(find.textContaining('Dictation stopped'), findsOneWidget);
    expect(speech.listens, 3);
  });

  testWidgets('tapping again stops listening', (tester) async {
    final speech = _FakeSpeech();
    await pumpComposer(tester, speech);
    await tester.tap(mic);
    await tester.pump();
    await tester.tap(mic);
    await tester.pump();
    expect(speech.stops, 1);
    expect(find.byTooltip('Speak'), findsOneWidget);

    // A second session reuses the recognizer.
    await tester.tap(mic);
    await tester.pump();
    expect(speech.inits, 1);
    expect(speech.listens, 2);
    expect(find.byTooltip('Stop dictation'), findsOneWidget);
  });

  testWidgets('unavailable speech shows a message and leaves text alone', (
    tester,
  ) async {
    await pumpComposer(tester, _FakeSpeech(available: false));
    controller.text = 'draft';
    await tester.tap(mic);
    await tester.pump();
    expect(find.textContaining('Speech input is not available'), findsOne);
    expect(controller.text, 'draft');
    expect(find.byTooltip('Speak'), findsOneWidget);
  });

  testWidgets('a blocking launcher is explained instead of crashing', (
    tester,
  ) async {
    final speech = _FakeSpeech(blocked: 'CodeFusion Control lacks text');
    await pumpComposer(tester, speech);
    await tester.tap(mic);
    await tester.pump();
    expect(find.text('CodeFusion Control lacks text'), findsOneWidget);
    expect(speech.onWords, isNull);
  });
}
