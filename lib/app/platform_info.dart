import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Platform helpers that distinguish real mobile devices from desktop while
/// still respecting [debugDefaultTargetPlatformOverride] in widget tests.
///
/// `flutter_test` defaults [defaultTargetPlatform] to [TargetPlatform.android]
/// on desktop hosts, so checking [defaultTargetPlatform] directly would make
/// desktop tests look like Android unless overridden.
class PlatformInfo {
  const PlatformInfo._();

  /// True on Android and iOS devices, or when a test explicitly overrides
  /// [debugDefaultTargetPlatformOverride] to Android/iOS.
  static bool get isMobile {
    if (kIsWeb) return false;
    final override = debugDefaultTargetPlatformOverride;
    if (override != null) {
      return override == TargetPlatform.android ||
          override == TargetPlatform.iOS;
    }
    return Platform.isAndroid || Platform.isIOS;
  }

  /// What the text calls the computer the Host runs on: "Mac" on a Mac,
  /// "PC" on Windows, otherwise "computer" (a phone can't tell what it
  /// paired with).
  static String get computer {
    if (isMobile || kIsWeb) return 'computer';
    if (Platform.isMacOS) return 'Mac';
    if (Platform.isWindows) return 'PC';
    return 'computer';
  }
}
