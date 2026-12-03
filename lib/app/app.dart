import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/home_screen.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final store = getIt<WorkspaceStore>();
    return SignalBuilder(
      builder: (context) {
        return MaterialApp(
          title: 'CodeFusion',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: store.isDarkTheme.value ? ThemeMode.dark : ThemeMode.light,
          home: const HomeScreen(),
        );
      },
    );
  }
}
