import 'dart:io';

import 'package:core/io.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

Map<String, Object?> _model(
  String value,
  String resolved,
  String name, {
  bool effort = true,
}) => {
  'value': value,
  'resolvedModel': resolved,
  'displayName': name,
  'supportsEffort': effort,
  'supportedEffortLevels': ['low', 'medium', 'high', 'xhigh', 'max'],
};

void main() {
  test('lists the aliases by the version each runs, the recommended one '
      'first, then the earlier versions by family', () {
    final models = ClaudeInitialize.parseModels({
      'models': [
        _model('default', 'claude-opus-5-6', 'Default (recommended)'),
        _model('fable', 'claude-fable-5-2', 'Fable 5.2'),
        _model('opus', 'claude-opus-5-6', 'Opus 5.6'),
        _model('sonnet', 'claude-sonnet-5-5', 'Sonnet 5.5'),
        _model('haiku', 'claude-haiku-5-5', 'Haiku 5.5', effort: false),
        _model('claude-sonnet-5', 'claude-sonnet-5', 'Sonnet 5'),
        _model('claude-opus-5-5', 'claude-opus-5-5', 'Opus 5.5'),
        _model('claude-nova-1', 'claude-nova-1', 'Nova 1'),
        _model('claude-opus-5', 'claude-opus-5', 'Opus 5'),
        // What `opus` already runs isn't listed twice.
        _model('claude-opus-5-6', 'claude-opus-5-6', 'Opus 5.6'),
      ],
    });
    expect(models.map((m) => m.id), [
      'opus',
      'fable',
      'sonnet',
      'haiku',
      'claude-opus-5-5',
      'claude-opus-5',
      'claude-sonnet-5',
      'claude-nova-1',
    ]);
    expect(models.first.label, 'Claude Opus 5.6');
    expect(models.first.levels, ['low', 'medium', 'high', 'xhigh', 'max']);
    expect(models[3].levels, isEmpty);
    expect(models[4].label, 'Claude Opus 5.5');
  });

  test('with no aliases, every model is listed', () {
    final models = ClaudeInitialize.parseModels({
      'models': [_model('claude-opus-6', 'claude-opus-6', 'Claude Opus 6')],
    });
    expect(models.single.id, 'claude-opus-6');
    // Not "Claude Claude Opus 6".
    expect(models.single.label, 'Claude Opus 6');
  });

  test('a reply without models lists none', () {
    expect(ClaudeInitialize.parseModels({}), isEmpty);
    expect(
      ClaudeInitialize.parseModels({
        'models': ['junk', 42],
      }),
      isEmpty,
    );
  });

  // Asks the installed Claude Code; no model turn is run.
  final installed =
      PlatformEnv.current.findExecutable(
        PlatformEnv.current.inHome(['.local', 'bin', 'claude']),
      ) !=
      null;
  test(
    'the installed Claude Code names its models',
    () async {
      final models = await ClaudeCodeAdapter().listModels();
      expect(models.map((m) => m.id), contains('opus'));
      expect(models.first.label, matches(RegExp(r'^Claude \w+ \d')));
    },
    skip: installed && !Platform.environment.containsKey('CI')
        ? false
        : 'needs Claude Code installed',
  );
}
