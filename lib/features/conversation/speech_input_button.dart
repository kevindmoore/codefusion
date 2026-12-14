import 'dart:io';

import 'package:codefusion/features/conversation/macos_speech_guard.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// What the mic button needs from a speech recognizer. Tests swap in a fake;
/// the app uses [DeviceSpeechEngine].
abstract class SpeechEngine {
  /// Asks for mic and speech permission once. False when speech input is not
  /// available on this device or the user said no.
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String error) onError,
  });

  /// Streams words heard so far; `isFinal` is true for the last result.
  Future<void> listen(void Function(String words, bool isFinal) onWords);

  Future<void> stop();
}

/// Thrown by [SpeechEngine.initialize] when speech must not start; the
/// message says why and what to do.
class SpeechBlocked implements Exception {
  const SpeechBlocked(this.message);
  final String message;
}

/// The platform recognizer from the speech_to_text package.
class DeviceSpeechEngine implements SpeechEngine {
  DeviceSpeechEngine({MacosSpeechGuard? macosGuard})
    : _macosGuard = macosGuard ?? MacosSpeechGuard();

  /// Quiet this long after speaking ends dictation.
  static const silenceTimeout = Duration(seconds: 5);

  /// Longest single dictation, however much is said.
  static const maxListen = Duration(seconds: 60);

  final _speech = SpeechToText();
  final MacosSpeechGuard _macosGuard;

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String error) onError,
  }) async {
    if (Platform.isMacOS) {
      final launcher = await _macosGuard.blockingLauncher();
      if (launcher != null) {
        throw SpeechBlocked(
          '$launcher started CodeFusion but has no microphone/speech '
          'permission text, so macOS would close CodeFusion. Rebuild '
          '$launcher, or open CodeFusion on its own, to use the mic.',
        );
      }
    }
    return _speech.initialize(
      onStatus: onStatus,
      onError: (e) => onError(e.errorMsg),
    );
  }

  @override
  Future<void> listen(void Function(String words, bool isFinal) onWords) =>
      _speech.listen(
        onResult: (SpeechRecognitionResult r) =>
            onWords(r.recognizedWords, r.finalResult),
        // Stops once you stop talking, not at a fixed clock, so a long
        // request is not cut off mid-sentence; the cap ends a mic left on.
        listenOptions: SpeechListenOptions(
          pauseFor: silenceTimeout,
          listenFor: maxListen,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
      );

  @override
  Future<void> stop() => _speech.stop();
}

/// A small mic at the right of the composer. Tap to speak; the words land in
/// [controller] after whatever is already typed. Tap again to stop.
class SpeechInputButton extends StatefulWidget {
  const SpeechInputButton({super.key, required this.controller, this.engine});

  final TextEditingController controller;

  /// Defaults to the device recognizer.
  final SpeechEngine? engine;

  @override
  State<SpeechInputButton> createState() => _SpeechInputButtonState();
}

class _SpeechInputButtonState extends State<SpeechInputButton> {
  late final SpeechEngine _engine = widget.engine ?? DeviceSpeechEngine();
  bool? _available;
  bool _listening = false;

  /// The draft as it was when listening began; heard words go after it.
  String _prefix = '';

  @override
  void didUpdateWidget(SpeechInputButton old) {
    super.didUpdateWidget(old);
    // Another conversation's draft: stop writing into the old one.
    if (old.controller != widget.controller && _listening) _stop();
  }

  @override
  void dispose() {
    if (_listening) _engine.stop();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_listening) return _stop();
    var problem =
        'Speech input is not available. Check microphone and '
        'speech recognition permissions.';
    if (_available == null) {
      try {
        _available = await _engine.initialize(
          onStatus: _onStatus,
          onError: (_) => _setListening(false),
        );
      } on SpeechBlocked catch (e) {
        _available = false;
        problem = e.message;
      } on PlatformException {
        _available = false;
      } on MissingPluginException {
        _available = false;
      }
    }
    if (!mounted) return;
    if (_available != true) {
      // Retry next tap: the user may grant permission in Settings.
      _available = null;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    final text = widget.controller.text;
    _prefix = text.isEmpty || text.endsWith(' ') || text.endsWith('\n')
        ? text
        : '$text ';
    _setListening(true);
    try {
      await _engine.listen(_onWords);
    } on PlatformException {
      _setListening(false);
    }
  }

  Future<void> _stop() async {
    _setListening(false);
    await _engine.stop();
  }

  void _onStatus(String status) {
    if (status == 'done' || status == 'notListening') _setListening(false);
  }

  void _onWords(String words, bool isFinal) {
    if (!mounted || words.isEmpty) return;
    final text = '$_prefix$words';
    widget.controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    if (isFinal) _setListening(false);
  }

  void _setListening(bool value) {
    if (mounted && _listening != value) setState(() => _listening = value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      key: const ValueKey('composer-speech'),
      tooltip: _listening ? 'Stop dictation' : 'Speak',
      onPressed: _toggle,
      iconSize: 18,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      // As tall as one line of text, so the box does not grow on phones.
      constraints: const BoxConstraints.tightFor(width: 30, height: 30),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: _listening ? scheme.errorContainer : null,
      ),
      icon: Icon(
        _listening ? Icons.mic : Icons.mic_none,
        color: _listening ? scheme.error : scheme.outline,
      ),
    );
  }
}
