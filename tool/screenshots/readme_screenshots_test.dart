// Renders README screenshots of the real app in demo mode (the sample
// project in lib/services/demo/, no real projects or conversations). Run with
// tool/make_screenshots.sh, which writes the PNGs to docs/images/. It lives
// outside test/ so CI (Linux, other fonts) never compares against these
// Mac-rendered images; that is also why the analyzer doesn't count it as a
// test.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';

import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/home_screen.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/demo/demo_data.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _window = Size(1440, 900);

/// Real fonts: tests otherwise draw every glyph as a box.
Future<void> _loadFonts() async {
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      (throw StateError('Run via tool/make_screenshots.sh (FLUTTER_ROOT)'));
  final material = '$flutterRoot/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      final bytes = File(path).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  final roboto = [
    for (final w in ['Regular', 'Medium', 'Bold', 'Light'])
      '$material/Roboto-$w.ttf',
  ];
  // Roboto also stands in for the platform font names some styles ask for.
  for (final family in [
    'Roboto',
    '.AppleSystemUIFont',
    'CupertinoSystemText',
    'CupertinoSystemDisplay',
  ]) {
    await load(family, roboto);
  }
  await load('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
  await load('monospace', ['/System/Library/Fonts/SFNSMono.ttf']);
}

/// Text whose style names no font family draws in the test engine's box
/// font, whatever fonts are loaded. Wrap each such paragraph in a Roboto
/// span, then repaint (no rebuild, so the change sticks for the capture).
Future<void> _useRealFontEverywhere(WidgetTester tester) async {
  void visit(RenderObject node) {
    if (node is RenderParagraph && node.text.style?.fontFamily == null) {
      node.text = TextSpan(
        style: const TextStyle(fontFamily: 'Roboto'),
        children: [node.text],
      );
    }
    node.visitChildren(visit);
  }

  visit(tester.binding.rootElement!.renderObject!);
  await tester.pump();
}

void main() {
  setUpAll(_loadFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    configureDependencies(demo: true);
    HomeScreen.isMobileDevice = () => false;
  });

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = _window * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();
    final store = getIt<WorkspaceStore>();
    store.selectedProjectId.value = DemoData.projectId;
    await tester.pumpAndSettle();
    await store.openConversation(DemoData.conversationId);
    await store.refreshChangedFiles();
    await tester.pumpAndSettle();
    // Minimize every tab of the (empty) bottom group: Terminal, App Runner,
    // Runner Logs. Its minimize button is the only one low on the screen.
    final minimize = find.byIcon(Icons.minimize);
    for (var i = 0; i < 5; i++) {
      final count = minimize.evaluate().length;
      final low = [
        for (var j = 0; j < count; j++)
          if (tester.getCenter(minimize.at(j)).dy > 300) j,
      ];
      if (low.isEmpty) break;
      await tester.tap(minimize.at(low.first));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('diff', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Diff Viewer'));
    await tester.pumpAndSettle();
    await _useRealFontEverywhere(tester);
    await expectLater(
      find.byType(App),
      matchesGoldenFile('../../docs/images/diff.png'),
    );
  });

  testWidgets('workspace', (tester) async {
    await pumpApp(tester);
    await _useRealFontEverywhere(tester);
    await expectLater(
      find.byType(App),
      matchesGoldenFile('../../docs/images/workspace.png'),
    );
  });
}
