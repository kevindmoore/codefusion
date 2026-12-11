import 'dart:async';
import 'dart:io';

import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:codefusion/services/host_launcher.dart';
import 'package:codefusion/services/macos_bookmark_service.dart';
import 'package:codefusion/services/native_splash.dart';
import 'package:codefusion/services/network_watcher.dart';
import 'package:codefusion/services/notification_service.dart';
import 'package:codefusion/services/update_checker.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final endpoints = HostEndpointService();
  configureDependencies(
    hostUri: await endpoints.loadUri(),
    accessToken: await endpoints.loadAccessToken(),
    hostKey: await endpoints.loadHostKey(),
    alternateUris: await endpoints.loadAlternateUris(),
    // Only a phone offers the demo (on its pairing screen).
    demo: PlatformInfo.isMobile && await endpoints.loadDemoMode(),
  );
  _startBundledHost();
  _watchNetwork();
  _checkForUpdate();
  unawaited(getIt<NotificationService>().init());
  await getIt<MacosBookmarkService>().restoreAllBookmarks();
  runApp(const AppRestarter(child: App()));
  NativeSplash.hideAfterFirstFrame();
}

/// Phones: check the connection the moment Wi-Fi ↔ cellular changes. The
/// short ping keeps a still-working socket (e.g. cellular added while on
/// Wi-Fi) and replaces a dead one at once.
void _watchNetwork() {
  if (!PlatformInfo.isMobile) return;
  NetworkWatcher(
    changes: Connectivity().onConnectivityChanged,
    onNetworkChanged: () => getIt<WorkspaceStore>().reconnectIfNeeded(
      aliveTimeout: const Duration(seconds: 3),
    ),
  ).start();
}

/// Desktop release builds (macOS, Windows): look for a newer published
/// release once at launch.
/// The app bar shows a button when there is one. Debug runs skip it.
void _checkForUpdate() {
  if (!kReleaseMode || kIsWeb) return;
  if (!Platform.isMacOS && !Platform.isWindows) return;
  unawaited(getIt<UpdateChecker>().check());
}

/// macOS app with a bundled Host: start it unless one already answers (the
/// home screen connects once this is done), then re-check whenever the
/// connection drops so the app bar can offer to start it again.
void _startBundledHost() {
  final launcher = getIt<HostLauncher>();
  if (!launcher.isAvailable) return;
  unawaited(
    launcher.startOnLaunch().then((_) {
      final store = getIt<WorkspaceStore>();
      effect(() {
        if (!store.isConnected.value) unawaited(launcher.refreshStatus());
      });
    }),
  );
}
