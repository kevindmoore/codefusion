import 'dart:io' show Platform;
import 'dart:ui' show AppExitResponse;

import 'package:core/io.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;

/// The macOS side of the bundled Host (`macos/Runner/HostServiceChannel.swift`):
/// the "Start Host when you log in" item (SMAppService, macOS 13+) and
/// stopping the Host when the app quits (done in Dart off macOS).
class HostServiceChannel {
  HostServiceChannel({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('codefusion/host_service');

  final MethodChannel _channel;

  /// Login item states, as returned by [loginItemStatus].
  static const enabled = 'enabled';
  static const notRegistered = 'notRegistered';
  static const requiresApproval = 'requiresApproval';

  /// The LaunchAgent plist is not in the app (a build without the Host).
  static const notFound = 'notFound';

  /// macOS older than 13, or not macOS at all.
  static const unsupported = 'unsupported';

  /// The login item's state; [unsupported] when the native side is absent.
  Future<String> loginItemStatus() async {
    try {
      return await _channel.invokeMethod<String>('loginItemStatus') ??
          unsupported;
    } on MissingPluginException {
      return unsupported;
    }
  }

  /// Turns the login item on or off and returns its new state. Throws a
  /// [PlatformException] with macOS's reason when it fails.
  Future<String> setLoginItem({required bool enabled}) async {
    final status = await _channel.invokeMethod<String>(
      enabled ? 'registerLoginItem' : 'unregisterLoginItem',
    );
    return status ?? unsupported;
  }

  /// Opens System Settings → General → Login Items, where macOS may ask the
  /// user to allow the item.
  Future<void> openLoginItemsSettings() async {
    try {
      await _channel.invokeMethod<void>('openLoginItemsSettings');
    } on MissingPluginException {
      // Nothing to open off macOS.
    }
  }

  /// The Host process to stop when the app quits; `null` keeps it running.
  ///
  /// macOS stops it natively (SIGTERM from `applicationWillTerminate`).
  /// Elsewhere the app stops it from Dart when its window asks to close,
  /// with [PlatformCommands.stop] (on Windows, `taskkill` of its tree).
  Future<void> setStopOnQuitPid(int? pid) async {
    if (!Platform.isMacOS) {
      _stopOnQuitPid = pid;
      if (pid != null) {
        _exitListener ??= AppLifecycleListener(onExitRequested: _stopOnExit);
      }
      return;
    }
    try {
      await _channel.invokeMethod<void>('setStopOnQuitPid', {'pid': pid});
    } on MissingPluginException {
      // A build without the native side: the Host keeps running.
    }
  }

  int? _stopOnQuitPid;
  AppLifecycleListener? _exitListener;

  Future<AppExitResponse> _stopOnExit() async {
    final pid = _stopOnQuitPid;
    if (pid != null) PlatformCommands.current.stop(pid);
    return AppExitResponse.exit;
  }
}
