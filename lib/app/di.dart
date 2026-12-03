import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:codefusion/services/macos_bookmark_service.dart';
import 'package:get_it/get_it.dart';
import 'package:host_client/host_client.dart';
import 'package:signals/signals_flutter.dart';

final getIt = GetIt.instance;

void configureDependencies({Uri? hostUri, String? accessToken}) {
  SignalsObserver.instance = null;
  if (!getIt.isRegistered<HostEndpointService>()) {
    getIt.registerLazySingleton<HostEndpointService>(HostEndpointService.new);
  }
  if (!getIt.isRegistered<MacosBookmarkService>()) {
    getIt.registerLazySingleton<MacosBookmarkService>(MacosBookmarkService.new);
  }
  if (getIt.isRegistered<HostClient>()) return;
  final uri = hostUri ?? Uri.parse('ws://127.0.0.1:7420');
  getIt.registerLazySingleton<HostClient>(
    () => HostClient(uri, accessToken: accessToken),
  );
  getIt.registerLazySingleton<WorkspaceStore>(
    () => WorkspaceStore(getIt<HostClient>()),
  );
}
