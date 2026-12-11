import 'package:core/core.dart';

/// The sample workspace shown in demo mode (and in the README screenshots):
/// a made-up "weather_app" project with a few conversations and changes.
/// Nothing here comes from a real Mac.
abstract final class DemoData {
  static const projectId = 'demo-p1';
  static const conversationId = 'demo-c1';
  static const rootPath = '/Users/you/Projects/weather_app';

  /// A fixed moment, so screenshots come out the same every time.
  static final _now = DateTime.utc(2026, 12, 10, 15);
  static DateTime at(int minutesAgo) =>
      _now.subtract(Duration(minutes: minutesAgo));

  static List<Project> projects() => [
    Project(
      id: projectId,
      name: 'weather_app',
      rootPath: rootPath,
      createdAt: at(600),
      updatedAt: at(5),
    ),
    Project(
      id: 'demo-p2',
      name: 'recipe_box',
      rootPath: '/Users/you/Projects/recipe_box',
      createdAt: at(900),
      updatedAt: at(200),
    ),
  ];

  static Conversation _conversation(
    String id,
    String title,
    ProviderKind provider,
    int ago, {
    String? model,
  }) => Conversation(
    id: id,
    projectId: projectId,
    title: title,
    provider: provider,
    model: model,
    createdAt: at(ago + 30),
    updatedAt: at(ago),
  );

  static Map<String, List<Conversation>> conversations() => {
    projectId: [
      _conversation(
        conversationId,
        'Add an hourly forecast',
        ProviderKind.claudeCode,
        1,
        model: 'claude-sonnet-5-5',
      ),
      _conversation(
        'demo-c2',
        'Fix the unit toggle on Settings',
        ProviderKind.codex,
        90,
      ),
      _conversation(
        'demo-c3',
        'Explain the caching layer',
        ProviderKind.antigravity,
        300,
      ),
    ],
  };

  static ConversationMessage _message(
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
    createdAt: at(30 - n),
  );

  static String toolInput(String key, String value) =>
      '{"$key":"${value.replaceAll('"', r'\"')}"}';

  static Map<String, List<ConversationMessage>> history() {
    const c = conversationId;
    return {
      c: [
        _message(
          c,
          1,
          'user',
          'Add an hourly forecast under the current conditions. Show the '
              'next 12 hours as a horizontal list, and add a test.',
        ),
        _message(
          c,
          2,
          'assistant',
          "I'll look at how the current conditions are fetched first.",
        ),
        _message(
          c,
          3,
          'tool',
          'Used tool: Read',
          tool: toolInput(
            'file_path',
            '$rootPath/lib/data/forecast_repository.dart',
          ),
        ),
        _message(
          c,
          4,
          'tool',
          'Used tool: Edit',
          tool: toolInput(
            'file_path',
            '$rootPath/lib/data/forecast_repository.dart',
          ),
        ),
        _message(
          c,
          5,
          'tool',
          'Used tool: Write',
          tool: toolInput(
            'file_path',
            '$rootPath/lib/ui/hourly_forecast_strip.dart',
          ),
        ),
        _message(
          c,
          6,
          'tool',
          'Used tool: Bash',
          tool: toolInput(
            'command',
            'flutter test test/hourly_forecast_test.dart',
          ),
        ),
        _message(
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

  /// The project's uncommitted changes, as `git.getChanges` lists them.
  static const changedFiles = <Map<String, Object?>>[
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

  static Map<String, Object?> _line(
    String kind,
    String content,
    int? oldLine,
    int? newLine,
  ) => {
    'kind': kind,
    'content': content,
    'oldLineNumber': oldLine,
    'newLineNumber': newLine,
  };

  /// One diff hunk, shown for whichever changed file is opened.
  static Map<String, Object?> hunk() => {
    'header': '@@ -24,6 +24,22 @@ class ForecastRepository {',
    'oldStart': 24,
    'oldCount': 6,
    'newStart': 24,
    'newCount': 22,
    'lines': [
      _line(
        'context',
        '  Future<Forecast> current(Location at) async {',
        24,
        24,
      ),
      _line('context', "    final json = await _api.get('/now', at);", 25, 25),
      _line('delete', '    return Forecast.fromJson(json);', 26, null),
      _line(
        'add',
        '    return Forecast.fromJson(json, unit: _unit);',
        null,
        26,
      ),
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
      _line('add', "    final json = await _api.get('/hourly', at);", null, 36),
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

  /// What the pretend agent says back in demo mode.
  static const reply =
      'This is the demo, so no AI ran. Paired with your computer, CodeFusion '
      'would send this to the coding tool you picked (Claude Code, Codex, '
      'Antigravity, OpenCode or a local model) and stream its answer here, '
      'like this one.\n\n'
      'You would see each file it reads and edits, answer its permission '
      'prompts, then review the changes in **Diff** and commit from your '
      'phone. To try it for real, leave the demo and pair with the '
      'CodeFusion app on your computer.';
}
