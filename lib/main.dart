import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:codefusion/services/macos_bookmark_service.dart';
import 'package:codefusion/services/native_splash.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final endpoints = HostEndpointService();
  configureDependencies(
    hostUri: await endpoints.loadUri(),
    accessToken: await endpoints.loadAccessToken(),
    hostKey: await endpoints.loadHostKey(),
    alternateUris: await endpoints.loadAlternateUris(),
  );
  await getIt<MacosBookmarkService>().restoreAllBookmarks();
  runApp(const App());
  NativeSplash.hideAfterFirstFrame();
}
