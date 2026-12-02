import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:get_it/get_it.dart';
import 'package:host_client/host_client.dart';
import 'package:signals/signals_flutter.dart';

final getIt = GetIt.instance;

void configureDependencies({Uri? hostUri}) {
  SignalsObserver.instance = null;
  if (getIt.isRegistered<HostClient>()) return;
  final uri = hostUri ?? Uri.parse('ws://127.0.0.1:7420');
  getIt.registerLazySingleton<HostClient>(() => HostClient(uri));
  getIt.registerLazySingleton<WorkspaceStore>(
    () => WorkspaceStore(getIt<HostClient>()),
  );
}
