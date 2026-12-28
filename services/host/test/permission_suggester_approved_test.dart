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

  test('when every program is allowed, the prompt says what is left', () {
    final s = _suggest('cat a.txt > ~/notes.txt', ['Bash(cat *)']);
    expect(s.segmentRules, isEmpty);
    expect(s.note, contains('~/notes.txt'));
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

  test('a variable is remembered by name, whatever its value', () {
    const cmd =
        r'export PATH="/Users/kevin/flutter/bin:$PATH" && dart analyze lib '
        '&& flutter test && TOKEN=abc dart run x.dart';
    final s = _suggest(cmd, ['Bash(dart *)']);
    expect(s.segmentRules, [
      'Bash(PATH=*)',
      'Bash(flutter *)',
      'Bash(TOKEN=*)',
    ]);
    expect(s.note, isNull);
    final saved = [
      _allow('Bash(dart *)'),
      for (final r in s.segmentRules) _allow(r),
    ];
    bool? check(String c) =>
        PermissionRuleMatcher.evaluate(saved, 'Bash', {'command': c});
    expect(check(cmd), isTrue);
    expect(check(r'export PATH="/opt/x:$PATH"; dart test'), isTrue);
    expect(check('TOKEN=other dart test'), isTrue);
    expect(check('HOME=/x dart test'), isNull, reason: 'another variable');
    expect(check('TOKEN=x perl a.pl'), isNull, reason: 'another program');
  });

  test('a rule saved by an earlier version for one export still works', () {
    const export = r'export PATH="/Users/kevin/flutter/bin:$PATH"';
    final saved = [_allow('Bash(dart *)'), _allow('Bash($export)')];
    bool? check(String c) =>
        PermissionRuleMatcher.evaluate(saved, 'Bash', {'command': c});
    expect(check('$export && dart test'), isTrue);
    expect(check(r'export PATH="/tmp/evil:$PATH" && dart test'), isNull);
  });

  test('a file outside the project is remembered by folder', () {
    PermissionSuggestion suggest(String c) => PermissionSuggester.suggest(
      'Bash',
      {'command': c},
      savedRules: [_allow('Bash(cat *)')],
      home: '/Users/me',
      root: '/Users/me/app',
    );
    final s = suggest('cat a.txt > ~/notes/today.txt');
    expect(s.segmentRules, ['Edit(/Users/me/notes/**)']);
    final saved = [_allow('Bash(cat *)'), _allow(s.segmentRules.single)];
    bool? check(String c) => PermissionRuleMatcher.evaluate(
      saved,
      'Bash',
      {'command': c},
      home: '/Users/me',
      root: '/Users/me/app',
    );
    expect(check('cat b.txt > ~/notes/other.txt'), isTrue);
    expect(check('cat b.txt > ~/notes/../.zshrc'), isNull);
    expect(check('cat b.txt > ~/.zshrc'), isNull);
    // Too much to offer: all of home, hidden folders, the system.
    for (final target in [
      '~/x',
      '~/.ssh/config',
      '/etc/hosts',
      '~/Library/x/y',
    ]) {
      final s = suggest('cat a.txt > $target');
      expect(s.segmentRules, isEmpty, reason: target);
      expect(s.note, contains(target), reason: target);
    }
  });

  test('a shell prompt never offers one exact command line', () {
    for (final c in [
      'if [[ -f a.txt ]]; then cat a.txt && echo ok; fi',
      r'cd $((x)); dart test',
      'git diff --output=x',
      r'$TOOL --version',
      'rm -rf build && dart test',
      'pkill -USR2 dart',
      r'env -i dart test',
      'cat a > /etc/hosts',
    ]) {
      final s = _suggest(c, []);
      expect(s.note, isNotNull, reason: c);
      expect(
        s.segmentRules.where((r) => !r.endsWith('*)')),
        isEmpty,
        reason: c,
      );
    }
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
