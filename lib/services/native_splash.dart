import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Removes the macOS startup splash (MainFlutterWindow.swift) once Flutter
/// has put its first frame on screen, so the window never shows black.
abstract final class NativeSplash {
  static const _channel = MethodChannel('codefusion/splash');

  static void hideAfterFirstFrame() {
    if (!Platform.isMacOS) return;
    unawaited(
      WidgetsBinding.instance.waitUntilFirstFrameRasterized.then((_) async {
        try {
          await _channel.invokeMethod<void>('hide');
        } on MissingPluginException {
          // Not running in the macOS Runner (for example, tests).
        }
      }),
    );
  }
}
