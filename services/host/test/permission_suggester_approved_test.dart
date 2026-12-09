import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/permission_suggester.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

PermissionRule _allow(String pattern) => PermissionRule(
  id: pattern,
  pattern: pattern,
  allow: true,
  createdAt: DateTime.utc(2026),
);

PermissionSuggestion _suggest(String command, List<String> allowed) =>
    PermissionSuggester.suggest(
      'Bash',
      {'command': command},
      savedRules: [for (final p in allowed) _allow(p)],
    );

void main() {
  test('already-allowed commands are not offered again', () {
    final s = _suggest(
      'cd services/host && git status && dart test 2>&1 | tail -3',
      ['Bash(git *)', 'Bash(tail *)'],
    );
    // Only dart is new; cd needs no rule at all.
    expect(s.segmentRules, ['Bash(dart *)']);
    expect(s.alreadyAllowed, ['git', 'tail']);
  });

  test('an exactly-allowed command counts as allowed', () {
    final s = _suggest('rm -rf build && flutter build apk', [
      'Bash(rm -rf build)',
    ]);
    expect(s.segmentRules, ['Bash(flutter *)']);
    expect(s.alreadyAllowed, ['rm']);
  });

  test('when every program is allowed, only the exact command is offered', () {
    // It still asked, so something else needs approval (here, a write
    // outside the project): remembering `cat *` again would not help.
    final s = _suggest('cat a.txt > ~/notes.txt', ['Bash(cat *)']);
    expect(s.segmentRules, ['Bash(cat a.txt > ~/notes.txt)']);
    expect(s.alreadyAllowed, ['cat']);
  });

  test('with nothing saved, every command is offered', () {
    final s = _suggest('git status && dart test', []);
    expect(s.segmentRules, ['Bash(git *)', 'Bash(dart *)']);
    expect(s.alreadyAllowed, isEmpty);
  });

  test('other tools have nothing already allowed', () {
    final s = PermissionSuggester.suggest('Edit', {'file_path': '/p/a.dart'});
    expect(s.alreadyAllowed, isEmpty);
  });

  test(
    'risky export offers exact segment rule (not export * or whole line) and '
    'approves future commands with the same export',
    () {
      const exportSeg = r'export PATH="/Users/kevin/flutter/bin:$PATH"';
      const cmd =
          '$exportSeg && dart format a.dart && dart analyze lib && '
          '(cd lib && dart test test/a_test.dart)';
      final s = _suggest(cmd, ['Bash(dart *)']);
      expect(s.segmentRules, ['Bash($exportSeg)']);
      expect(s.alreadyAllowed, ['dart']);

      final saved = [_allow('Bash(dart *)'), _allow(s.segmentRules.single)];
      expect(
        PermissionRuleMatcher.evaluate(saved, 'Bash', {'command': cmd}),
        isTrue,
      );
      // Approves other dart commands using the same exact export...
      expect(
        PermissionRuleMatcher.evaluate(saved, 'Bash', {
          'command': '$exportSeg && dart format other.dart',
        }),
        isTrue,
      );
      // ...but never approves a different export PATH.
      expect(
        PermissionRuleMatcher.evaluate(saved, 'Bash', {
          'command': r'export PATH="/tmp/evil:$PATH" && dart format a.dart',
        }),
        isNull,
      );
    },
  );

  test(
    'compound command with risky export and new commands offers each chip',
    () {
      const exportSeg = r'export PATH="/Users/kevin/flutter/bin:$PATH"';
      const cmd = '$exportSeg && flutter analyze && jq . out.json';
      final s = _suggest(cmd, []);
      expect(s.segmentRules, [
        'Bash($exportSeg)',
        'Bash(flutter *)',
        'Bash(jq *)',
      ]);
      final saved = [for (final r in s.segmentRules) _allow(r)];
      expect(
        PermissionRuleMatcher.evaluate(saved, 'Bash', {'command': cmd}),
        isTrue,
      );
    },
  );

  test(
    'unsafe redirect offers exact whole command instead of useless cat *',
    () {
      const cmd = 'cat a.txt > ~/notes.txt && echo done';
      final s = _suggest(cmd, []);
      expect(s.segmentRules, ['Bash($cmd)']);
      final saved = [_allow(s.segmentRules.single)];
      expect(
        PermissionRuleMatcher.evaluate(saved, 'Bash', {'command': cmd}),
        isTrue,
      );
    },
  );

  test('opaque syntax offers exact whole command instead of partial chips', () {
    const cmd = 'if [[ -f a.txt ]]; then cat a.txt && echo ok; fi';
    final s = _suggest(cmd, ['Bash(echo *)']);
    expect(s.segmentRules, ['Bash($cmd)']);
    expect(s.alreadyAllowed, ['echo']);
    final saved = [_allow('Bash(echo *)'), _allow(s.segmentRules.single)];
    expect(
      PermissionRuleMatcher.evaluate(saved, 'Bash', {'command': cmd}),
      isTrue,
    );
  });

  test('leading redirections still extract the command', () {
    final s1 = _suggest('2>/dev/null dart test', []);
    expect(s1.segmentRules, ['Bash(dart *)']);
    final s2 = _suggest('< /tmp/in.txt cat | grep foo', []);
    expect(s2.segmentRules, ['Bash(cat *)', 'Bash(grep *)']);
    final saved = [for (final r in s2.segmentRules) _allow(r)];
    expect(
      PermissionRuleMatcher.evaluate(saved, 'Bash', {
        'command': '< /tmp/in.txt cat | grep foo',
      }),
      isTrue,
    );
  });

  test('CRLF heredoc does not swallow subsequent commands', () {
    const cmd = "cat > /tmp/a.txt <<'EOF'\r\nhello\r\nEOF\r\ndart test";
    final s = _suggest(cmd, []);
    expect(s.segmentRules, ['Bash(cat *)', 'Bash(dart *)']);
    final saved = [for (final r in s.segmentRules) _allow(r)];
    expect(
      PermissionRuleMatcher.evaluate(saved, 'Bash', {'command': cmd}),
      isTrue,
    );
  });
}
