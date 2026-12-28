import 'dart:convert';
import 'dart:io';

import 'package:providers/providers.dart';
import 'package:test/test.dart';

void main() {
  group('ClaudeSettingsComposer', () {
    test('deny rules become asks; protected rules stay the only denies', () {
      final merged = {
        'model': 'opus',
        'hooks': {'Stop': []},
        'permissions': {
          'allow': ['Read'],
          'ask': ['Bash(git push *)'],
          'deny': ['Bash(python3 -c *)', 'Bash(rm -rf ~)'],
        },
      };
      final composed = ClaudeSettingsComposer.compose(merged, [
        'Bash(rm -rf ~)',
        'Bash(mkfs*)',
      ]);
      final perms = composed['permissions']! as Map;
      expect(perms['deny'], ['Bash(rm -rf ~)', 'Bash(mkfs*)']);
      expect(perms['ask'], ['Bash(git push *)', 'Bash(python3 -c *)']);
      expect(perms['allow'], ['Read']);
      expect(composed['model'], 'opus');
      expect(composed['hooks'], {'Stop': []});
    });

    test('the Host, not Claude, decides rm -rf below the root', () {
      const rule = 'Bash(rm -rf /*)';
      final composed = ClaudeSettingsComposer.compose(
        {
          'permissions': {
            'deny': [rule],
          },
        },
        [rule, 'Bash(rm -rf /)'],
      );
      final perms = composed['permissions']! as Map;
      expect(perms['deny'], ['Bash(rm -rf /)']);
      expect(perms['ask'], [rule]);
    });

    test('merges user, project and local files in Claude order', () {
      final home = Directory.systemTemp.createTempSync('cf-home-');
      final project = Directory.systemTemp.createTempSync('cf-proj-');
      addTearDown(() {
        home.deleteSync(recursive: true);
        project.deleteSync(recursive: true);
      });
      void write(String path, Object json) => (File(
        path,
      )..createSync(recursive: true)).writeAsStringSync(jsonEncode(json));
      write('${home.path}/.claude/settings.json', {
        'model': 'sonnet',
        'permissions': {
          'deny': ['Bash(perl -e *)'],
        },
      });
      write('${project.path}/.claude/settings.json', {
        'permissions': {
          'deny': ['Bash(cf deploy *)'],
        },
      });
      write('${project.path}/.claude/settings.local.json', {'model': 'opus'});

      final merged = ClaudeSettingsComposer.loadMerged(
        project.path,
        home: home.path,
      );
      expect(merged['model'], 'opus');
      expect(ClaudeSettingsComposer.overridableRules(merged, const []), [
        'Bash(perl -e *)',
        'Bash(cf deploy *)',
      ]);
    });

    test('buildArgs swaps settings files for the composed document', () {
      const request = ProviderTurnRequest(
        conversationId: 'c',
        workingDirectory: '/tmp',
        prompt: 'hi',
      );
      final args = ClaudeCodeAdapter.buildArgs(
        request,
        settingsPath: '/tmp/s.json',
      );
      final i = args.indexOf('--setting-sources');
      expect(args.sublist(i, i + 4), [
        '--setting-sources',
        '',
        '--settings',
        '/tmp/s.json',
      ]);
      expect(
        ClaudeCodeAdapter.buildArgs(request),
        isNot(contains('--setting-sources')),
      );
    });
  });
}
