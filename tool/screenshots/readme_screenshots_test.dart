// Renders README screenshots of the real app with demo data (no real
// projects or conversations). Run with tool/make_screenshots.sh, which
// writes the PNGs to docs/images/. It lives outside test/ so CI (Linux, other
// fonts) never compares against these Mac-rendered images; that is also why
// the analyzer doesn't count it as a test.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';

import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/home_screen.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/notification_service.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/support/fake_host_client.dart';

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
    // Text with no family falls back to the test font.
    'FlutterTest',
    'Ahem',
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

DateTime _at(int minutesAgo) =>
    DateTime.utc(2026, 12, 10, 15).subtract(Duration(minutes: minutesAgo));

ConversationMessage _msg(
  String conversationId,
  int n,
  String role,
  String text, {
  String? tool,
}) => ConversationMessage(
  id: '$conversationId-$n',
  conversationId: conversationId,
  role: role,
  text: text,
  toolDetails: tool,
  createdAt: _at(30 - n),
);

const _changed = [
  {
    'path': 'lib/data/forecast_repository.dart',
    'status': 'M',
    'additions': 18,
    'deletions': 2,
  },
  {
    'path': 'lib/ui/hourly_forecast_strip.dart',
    'status': 'A',
    'additions': 64,
    'deletions': 0,
  },
  {
    'path': 'test/hourly_forecast_test.dart',
    'status': 'A',
    'additions': 41,
    'deletions': 0,
  },
];

Map<String, Object?> _line(String kind, String content, int? o, int? n) => {
  'kind': kind,
  'content': content,
  'oldLineNumber': o,
  'newLineNumber': n,
};

final _hunk = {
  'header': '@@ -24,6 +24,22 @@ class ForecastRepository {',
  'oldStart': 24,
  'oldCount': 6,
  'newStart': 24,
  'newCount': 22,
  'lines': [
    _line('context', '  Future<Forecast> current(Location at) async {', 24, 24),
    _line('context', '    final json = await _api.get(\'/now\', at);', 25, 25),
    _line('delete', '    return Forecast.fromJson(json);', 26, null),
    _line('add', '    return Forecast.fromJson(json, unit: _unit);', null, 26),
    _line('context', '  }', 27, 27),
    _line('context', '', 28, 28),
    _line(
      'add',
      '  /// The next [hours] hours, cached for 10 minutes.',
      null,
      29,
    ),
    _line('add', '  Future<List<HourlyForecast>> hourly(', null, 30),
    _line('add', '    Location at, {', null, 31),
    _line('add', '    int hours = 12,', null, 32),
    _line('add', '  }) async {', null, 33),
    _line(
      'add',
      '    final cached = _cache.fresh(at, maxAge: _tenMinutes);',
      null,
      34,
    ),
    _line(
      'add',
      '    if (cached != null) return cached.take(hours).toList();',
      null,
      35,
    ),
    _line('add', '    final json = await _api.get(\'/hourly\', at);', null, 36),
    _line(
      'add',
      '    final list = HourlyForecast.listFromJson(json);',
      null,
      37,
    ),
    _line('add', '    _cache.put(at, list);', null, 38),
    _line('add', '    return list.take(hours).toList();', null, 39),
    _line('add', '  }', null, 40),
    _line('context', '}', 29, 41),
  ],
};

/// The demo Host: setup is done (no Welcome dialog) and the demo project has
/// a few changed files.
class _DemoHost extends FakeHostClient {
  @override
  Future<GitBaseline> captureBaseline({
    required String assignmentId,
    required String repositoryDir,
    required String executionDir,
    String? worktreePath,
  }) async => GitBaseline(
    assignmentId: assignmentId,
    repositoryDir: repositoryDir,
    executionDir: executionDir,
    branch: 'main',
    baseSha: 'a1b2c3d4e5f6',
    capturedAt: _at(40),
  );

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async => switch (method) {
    HostMethods.setupStatus => {
      'items': const [],
      'completedAt': '2026-12-01T00:00:00Z',
    },
    HostMethods.gitGetChanges => {'files': _changed},
    HostMethods.gitGetFileDiff => {
      'hunks': [_hunk],
    },
    _ => await super.request(method, payload),
  };
}

FakeHostClient _demoHost() {
  final project = Project(
    id: 'p1',
    name: 'weather_app',
    rootPath: '/Users/you/Projects/weather_app',
    createdAt: _at(600),
    updatedAt: _at(5),
  );
  final other = Project(
    id: 'p2',
    name: 'recipe_box',
    rootPath: '/Users/you/Projects/recipe_box',
    createdAt: _at(900),
    updatedAt: _at(200),
  );
  Conversation conv(
    String id,
    String title,
    ProviderKind provider,
    int ago, {
    String? model,
  }) => Conversation(
    id: id,
    projectId: 'p1',
    title: title,
    provider: provider,
    model: model,
    createdAt: _at(ago + 30),
    updatedAt: _at(ago),
  );

  const c = 'c1';
  return _DemoHost()
    ..projectList = [project, other]
    ..conversations = {
      'p1': [
        conv(
          c,
          'Add an hourly forecast',
          ProviderKind.claudeCode,
          1,
          model: 'claude-sonnet-5-5',
        ),
        conv('c2', 'Fix the unit toggle on Settings', ProviderKind.codex, 90),
        conv('c3', 'Explain the caching layer', ProviderKind.antigravity, 300),
      ],
    }
    ..history = {
      c: [
        _msg(
          c,
          1,
          'user',
          'Add an hourly forecast under the current conditions. Show the '
              'next 12 hours as a horizontal list, and add a test.',
        ),
        _msg(
          c,
          2,
          'assistant',
          "I'll look at how the current conditions are fetched first.",
        ),
        _msg(
          c,
          3,
          'tool',
          'Used tool: Read',
          tool:
              '{"file_path":"/Users/you/Projects/weather_app/lib/'
              'data/forecast_repository.dart"}',
        ),
        _msg(
          c,
          4,
          'tool',
          'Used tool: Edit',
          tool:
              '{"file_path":"/Users/you/Projects/weather_app/lib/'
              'data/forecast_repository.dart","old_string":"a",'
              '"new_string":"b"}',
        ),
        _msg(
          c,
          5,
          'tool',
          'Used tool: Write',
          tool:
              '{"file_path":"/Users/you/Projects/weather_app/lib/'
              'ui/hourly_forecast_strip.dart","content":"..."}',
        ),
        _msg(
          c,
          6,
          'tool',
          'Used tool: Bash',
          tool: '{"command":"flutter test test/hourly_forecast_test.dart"}',
        ),
        _msg(
          c,
          7,
          'assistant',
          'Done. The hourly forecast now shows under the current '
              'conditions.\n\n'
              '- `ForecastRepository.hourly()` asks the API for the next 12 '
              'hours (one extra request, cached for 10 minutes).\n'
              '- `HourlyForecastStrip` shows them as a horizontal list with '
              'the time, an icon and the temperature.\n'
              '- `test/hourly_forecast_test.dart` checks the list and the '
              'empty state. All 3 tests pass.\n\n'
              '```dart\n'
              'HourlyForecastStrip(\n'
              '  hours: forecast.hourly.take(12).toList(),\n'
              '  unit: settings.unit,\n'
              ')\n'
              '```',
        ),
      ],
    };
}

void main() {
  setUpAll(_loadFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    configureDependencies();
    await getIt.unregister<WorkspaceStore>();
    await getIt.unregister<HostClient>();
    final client = _demoHost();
    getIt.registerSingleton<HostClient>(client);
    getIt.registerSingleton<WorkspaceStore>(
      WorkspaceStore(client, notifications: getIt<NotificationService>()),
    );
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
    store.selectedProjectId.value = 'p1';
    await tester.pumpAndSettle();
    await store.openConversation('c1');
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
