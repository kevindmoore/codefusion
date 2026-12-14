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
  void Function(String status)? onStatus;
  void Function(String words, bool isFinal)? onWords;

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String error) onError,
  }) async {
    inits++;
    if (blocked != null) throw SpeechBlocked(blocked!);
    this.onStatus = onStatus;
    return available;
  }

  @override
  Future<void> listen(void Function(String words, bool isFinal) onWords) async {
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
    expect(find.byTooltip('Speak'), findsOneWidget);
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
    speech.onStatus!('done');
    await tester.pump();
    expect(find.byTooltip('Speak'), findsOneWidget);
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
