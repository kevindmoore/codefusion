import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/demo/demo_host_client.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:codefusion/services/host_launcher.dart';
import 'package:codefusion/services/local_host_token.dart';
import 'package:codefusion/services/macos_bookmark_service.dart';
import 'package:codefusion/services/notification_service.dart';
import 'package:codefusion/services/tunnel_rediscovery.dart';
import 'package:codefusion/services/update_checker.dart';
import 'package:get_it/get_it.dart';
import 'package:host_client/host_client.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:signals/signals_flutter.dart';

final getIt = GetIt.instance;

/// Registers the app's services. With [demo], the Host is a pretend one in
/// memory ([DemoHostClient]) and nothing connects to a Mac.
void configureDependencies({
  Uri? hostUri,
  String? accessToken,
  String? hostKey,
  List<Uri> alternateUris = const [],
  bool demo = false,
}) {
  SignalsObserver.instance = null;
  if (!getIt.isRegistered<HostEndpointService>()) {
    getIt.registerLazySingleton<HostEndpointService>(HostEndpointService.new);
  }
  if (!getIt.isRegistered<MacosBookmarkService>()) {
    getIt.registerLazySingleton<MacosBookmarkService>(MacosBookmarkService.new);
  }
  if (!getIt.isRegistered<NotificationService>()) {
    getIt.registerLazySingleton<NotificationService>(NotificationService.new);
  }
  if (!getIt.isRegistered<UpdateChecker>()) {
    getIt.registerLazySingleton<UpdateChecker>(
      () => UpdateChecker(
        currentVersion: () async => (await PackageInfo.fromPlatform()).version,
      ),
    );
  }
  if (getIt.isRegistered<HostClient>()) return;
  final uri = hostUri ?? Uri.parse('ws://127.0.0.1:7420');
  // Starts the Host bundled in the macOS app; inert anywhere else.
  getIt.registerLazySingleton<HostLauncher>(() => HostLauncher(hostUri: uri));
  getIt.registerLazySingleton<HostClient>(() {
    if (demo) return DemoHostClient();
    final client = HostClient(
      uri,
      // The desktop reads a local Host's token when it has none saved.
      accessToken: accessToken ?? LocalHostToken.read(uri),
      hostKey: hostKey,
      alternateUris: alternateUris,
    );
    // A phone paired over the free tunnel finds it again after it moves.
    TunnelRediscovery.attach(
      client,
      getIt<HostEndpointService>(),
      onSearching: (searching) {
        // Only ever runs while connecting, by which time the store exists.
        getIt<WorkspaceStore>().isRediscovering.value = searching;
      },
    );
    return client;
  });
  getIt.registerLazySingleton<WorkspaceStore>(() {
    final notifications = getIt<NotificationService>();
    final store = WorkspaceStore(
      getIt<HostClient>(),
      notifications: notifications,
    );
    notifications.onOpenConversation = store.openConversation;
    return store;
  }, dispose: (store) => store.dispose());
}

/// Whether the app is showing the demo instead of a real Host.
bool get isDemoMode =>
    getIt.isRegistered<HostClient>() && getIt<HostClient>() is DemoHostClient;

/// Replaces the Host connection and the workspace built on it: the demo, or
/// the real Host saved by pairing. Callers then rebuild the UI
/// ([AppRestarter.restart]) so no screen keeps the old workspace.
Future<void> switchHost({required bool demo}) async {
  if (getIt.isRegistered<WorkspaceStore>()) {
    final store = getIt<WorkspaceStore>();
    store.stopReconnecting();
    await store.client.disconnect();
    await getIt.unregister<WorkspaceStore>();
  }
  if (getIt.isRegistered<HostClient>()) await getIt.unregister<HostClient>();
  if (getIt.isRegistered<HostLauncher>()) {
    await getIt.unregister<HostLauncher>();
  }
  final endpoints = getIt<HostEndpointService>();
  await endpoints.saveDemoMode(demo);
  configureDependencies(
    hostUri: await endpoints.loadUri(),
    accessToken: await endpoints.loadAccessToken(),
    hostKey: await endpoints.loadHostKey(),
    alternateUris: await endpoints.loadAlternateUris(),
    demo: demo,
  );
}
