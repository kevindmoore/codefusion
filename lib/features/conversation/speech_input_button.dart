import 'dart:async';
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

  /// Streams words heard so far; `isFinal` is true for the last result. The
  /// recognizer may end a session by itself, reported as a status.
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
        // No time limits: the user decides when dictation is over.
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
      );

  @override
  Future<void> stop() => _speech.stop();
}

/// A small mic at the right of the composer. Tap to speak; the words land in
/// [controller] after whatever is already typed.
///
/// It listens through pauses until the user taps it again, types, or sends
/// the message (or leaves the app). Phones end a session after a short
/// silence whatever they are asked, so a new one is started each time.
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

  /// Lets the recognizer shut down before the next session starts.
  static const _restartDelay = Duration(milliseconds: 300);

  /// Failures in a row, with nothing heard between, that end dictation.
  static const _maxFailures = 3;

  /// Errors that only mean nobody spoke.
  static const _silence = {'error_no_match', 'error_speech_timeout'};

  /// The draft as it was when this session began; heard words go after it.
  String _prefix = '';

  /// What dictation last left in the box. Different text there means the
  /// user typed or sent it. Null when heard words are no longer wanted.
  String? _expected;
  Timer? _restart;
  int _failures = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onDraftChanged);
    // Never keep the mic on for an app that is not on screen. Desktops only
    // report hidden (minimized, say); phones report it before paused.
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (_listening) _stop();
      },
    );
  }

  @override
  void didUpdateWidget(SpeechInputButton old) {
    super.didUpdateWidget(old);
    if (old.controller == widget.controller) return;
    old.controller.removeListener(_onDraftChanged);
    widget.controller.addListener(_onDraftChanged);
    // Another conversation's draft: what is heard belongs to the old one.
    _expected = null;
    if (_listening) _stop();
  }

  @override
  void dispose() {
    _restart?.cancel();
    _lifecycle.dispose();
    widget.controller.removeListener(_onDraftChanged);
    if (_listening) _engine.stop();
    super.dispose();
  }

  /// Typing or sending ends dictation, and late words are dropped.
  void _onDraftChanged() {
    if (_expected == null || widget.controller.text == _expected) return;
    _expected = null;
    if (_listening) _stop();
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
          onError: _onError,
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
    _failures = 0;
    _setListening(true);
    await _listen();
  }

  /// Starts one session, adding to whatever is in the box now.
  Future<void> _listen() async {
    final text = widget.controller.text;
    _expected = text;
    _prefix = text.isEmpty || text.endsWith(' ') || text.endsWith('\n')
        ? text
        : '$text ';
    try {
      await _engine.listen(_onWords);
      // Stopped while it was starting.
      if (!_listening) await _engine.stop();
    } on Exception {
      _giveUp();
    }
  }

  Future<void> _stop() async {
    _restart?.cancel();
    _setListening(false);
    await _engine.stop();
  }

  void _onStatus(String status) {
    if (status == 'done' || status == 'notListening') _listenAgain();
  }

  void _listenAgain() {
    if (!mounted || !_listening || (_restart?.isActive ?? false)) return;
    _restart = Timer(_restartDelay, () {
      if (mounted && _listening) _listen();
    });
  }

  void _onError(String error) {
    if (!mounted || !_listening) return;
    if (!_silence.contains(error) && ++_failures >= _maxFailures) {
      return _giveUp();
    }
    _listenAgain();
  }

  void _giveUp() {
    if (!mounted || !_listening) return;
    _stop();
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('Dictation stopped: speech recognition is not working.'),
      ),
    );
  }

  void _onWords(String words, bool isFinal) {
    if (!mounted || _expected == null) return;
    if (words.isNotEmpty) {
      _failures = 0;
      final text = '$_prefix$words';
      _expected = text;
      widget.controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    if (isFinal && _listening) {
      // This session is over; end it now rather than wait to be told, so
      // less is missed before the next one.
      _engine.stop();
      _listenAgain();
    }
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
