import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:codefusion/services/host_launcher.dart';
import 'package:codefusion/services/macos_bookmark_service.dart';
import 'package:codefusion/services/notification_service.dart';
import 'package:codefusion/services/tunnel_rediscovery.dart';
import 'package:codefusion/services/update_checker.dart';
import 'package:get_it/get_it.dart';
import 'package:host_client/host_client.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:signals/signals_flutter.dart';

final getIt = GetIt.instance;

void configureDependencies({
  Uri? hostUri,
  String? accessToken,
  String? hostKey,
  List<Uri> alternateUris = const [],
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
    final client = HostClient(
      uri,
      accessToken: accessToken,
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
  });
}
