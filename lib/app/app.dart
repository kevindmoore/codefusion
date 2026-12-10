import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/home_screen.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Rebuilds [child] from scratch on [restart], so every screen picks up a
/// replaced workspace (entering or leaving the demo) instead of holding the
/// old one.
class AppRestarter extends StatelessWidget {
  const AppRestarter({super.key, required this.child});

  final Widget child;

  /// Negative while restarting: the old tree is removed for one frame
  /// before the new one is built, because some widgets (the platform menu
  /// bar) allow only one live instance and the old one is disposed only at
  /// the end of the frame that replaces it.
  static final _generation = ValueNotifier(0);

  static void restart() {
    final next = _generation.value.abs() + 1;
    _generation.value = -next;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _generation.value = next;
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _generation,
    builder: (_, generation, _) => generation < 0
        ? const ColoredBox(color: Color(0xFF000000))
        : KeyedSubtree(key: ValueKey(generation), child: child),
  );
}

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
