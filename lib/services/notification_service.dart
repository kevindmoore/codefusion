import 'dart:async';

import 'package:codefusion/app/platform_info.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Posts local Android/iOS notifications when an agent finishes a turn or
/// requests permission while the mobile app is not in the foreground.
class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    this.sender,
    this.canceller,
    this.onOpenConversation,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final Future<void> Function({
    required int id,
    required String title,
    required String body,
    required String channelId,
    required String channelName,
    String? payload,
  })?
  sender;

  /// Removes the notification [id], or all of them when null. Tests pass
  /// their own; otherwise the plugin does it.
  final Future<void> Function(int? id)? canceller;

  /// Invoked when the user taps a notification carrying a conversation id.
  void Function(String conversationId)? onOpenConversation;

  /// Tracks whether the app is currently visible; notifications only fire when
  /// the user is away from the app.
  bool isForeground = true;

  bool _initialized = false;

  /// One notification id per conversation and kind. A new one replaces the
  /// last instead of stacking: a chat used to leave an "Agent finished" for
  /// every turn and a prompt for every permission in the tray.
  final _ids = <String, int>{};
  int _nextId = 1;

  int _idFor(String kind, String conversationId) =>
      _ids.putIfAbsent('$kind:$conversationId', () => _nextId++);

  /// Clears every notification, e.g. when the app comes to the front: they
  /// were only there to bring the user back.
  Future<void> clearAll() => _cancel(null);

  Future<void> _cancel(int? id) async {
    final cancel = canceller;
    if (cancel != null) return cancel(id);
    if (!PlatformInfo.isMobile || !_initialized) return;
    try {
      if (id == null) {
        await _plugin.cancelAll();
      } else {
        await _plugin.cancel(id: id);
      }
    } catch (_) {
      // Ignore platform errors in headless/test environments.
    }
  }

  Future<void> init() async {
    if (_initialized || !PlatformInfo.isMobile) return;
    _initialized = true;
    try {
      // No permission prompt at launch: it covered the pairing screen
      // before the app could do anything. See [requestPermission].
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          final cid = response.payload;
          if (cid != null && cid.isNotEmpty) {
            onOpenConversation?.call(cid);
          }
        },
      );
    } catch (_) {
      // Ignore platform errors in headless/test environments.
    }
  }

  bool _permissionAsked = false;

  /// Asks once for permission to notify, the first time the phone is
  /// connected to its Mac, when the notifications have something to say.
  Future<void> requestPermission() async {
    if (_permissionAsked || !PlatformInfo.isMobile) return;
    _permissionAsked = true;
    try {
      if (!_initialized) await init();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (_) {
      // Ignore platform errors in headless/test environments.
    }
  }

  Future<void> notifyTurnCompleted({
    required String conversationId,
    required String title,
  }) async {
    if (isForeground) return;
    // The turn is over, so any prompt it raised has been answered or
    // dropped.
    final promptId = _ids['permission:$conversationId'];
    if (promptId != null) await _cancel(promptId);
    await _send(
      id: _idFor('done', conversationId),
      title: 'Agent finished',
      body: title.isEmpty ? 'Your conversation is ready.' : title,
      channelId: 'codefusion_agent',
      channelName: 'Agent updates',
      payload: conversationId,
    );
  }

  Future<void> notifyPermissionRequired({
    required String conversationId,
    required String toolName,
    required String description,
    bool isQuestion = false,
  }) async {
    if (isForeground) return;
    await _send(
      id: _idFor('permission', conversationId),
      title: isQuestion
          ? 'Agent has a question'
          : 'Permission needed: $toolName',
      body: description.isEmpty ? 'Open CodeFusion to respond.' : description,
      channelId: 'codefusion_permissions',
      channelName: 'Permission requests',
      payload: conversationId,
    );
  }

  Future<void> _send({
    required int id,
    required String title,
    required String body,
    required String channelId,
    required String channelName,
    String? payload,
  }) async {
    final send = sender;
    if (send != null) {
      await send(
        id: id,
        title: title,
        body: body,
        channelId: channelId,
        channelName: channelName,
        payload: payload,
      );
      return;
    }
    if (!PlatformInfo.isMobile) return;
    if (!_initialized) await init();
    try {
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      );
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (_) {}
  }
}
