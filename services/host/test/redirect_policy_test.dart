import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

const _root = '/Users/me/app';

PermissionRule _rule(String pattern) => PermissionRule(
  id: pattern,
  pattern: pattern,
  allow: true,
  createdAt: DateTime.utc(2026),
);

final _rules = [
  _rule('Bash(cat *)'),
  _rule('Bash(echo *)'),
  _rule('Bash(dart *)'),
  _rule('Bash(ls *)'),
  _rule('Bash(grep *)'),
];

bool? _bash(String command, {String? root = _root}) =>
    PermissionRuleMatcher.evaluate(
      _rules,
      'Bash',
      {'command': command},
      home: '/Users/me',
      root: root,
    );

void main() {
  group('a redirect inside the project or /tmp needs no exact rule', () {
    test('writing a project file with a heredoc', () {
      expect(_bash("cat > lib/a.dart <<'EOF'\nvoid main() {}\nEOF"), isTrue);
      expect(_bash('cat > $_root/lib/a.dart <<EOF\nx\nEOF'), isTrue);
      expect(_bash('dart run tool.dart > build/out.log 2>&1'), isTrue);
      expect(_bash('cd services/host && echo hi > notes.txt'), isTrue);
    });

    test('scratch files under /tmp', () {
      expect(_bash("cat > /tmp/probe/p.dart <<'EOF'\nx\nEOF"), isTrue);
      expect(_bash('echo 1 >> /private/tmp/x.txt'), isTrue);
      expect(_bash('grep -c x < /tmp/in.txt'), isTrue);
    });

    test('anywhere else still asks', () {
      expect(_bash('echo x > ~/.zshrc'), isNull);
      expect(_bash('echo x > /etc/hosts'), isNull);
      expect(_bash('cat < ~/.ssh/id_rsa'), isNull);
      expect(_bash('echo x > ../other/file'), isNull);
      expect(_bash('echo x > $_root/../other/file'), isNull);
      expect(_bash('echo x > $_root-evil/file'), isNull);
      expect(_bash(r'echo x > $HOME/file'), isNull);
      expect(_bash('echo x > .git/hooks/pre-commit'), isNull);
      expect(_bash('echo x > *.txt'), isNull);
    });

    test('a relative redirect after leaving the project asks', () {
      expect(_bash('cd /etc && echo x > hosts'), isNull);
      expect(_bash('cd .. && echo x > file'), isNull);
      expect(_bash('cd ~ && echo x > .zshrc'), isNull);
      expect(_bash('cd && echo x > .zshrc'), isNull);
      expect(_bash(r'cd $DIR && echo x > f'), isNull);
      expect(_bash('cd $_root/lib && echo x > f'), isTrue);
    });

    test('without a known project, only /tmp is safe', () {
      expect(_bash('echo x > out.txt', root: null), isNull);
      expect(_bash('echo x > /tmp/out.txt', root: null), isTrue);
    });

    test('the command itself still needs a rule', () {
      expect(_bash('python3 gen.py > lib/a.dart'), isNull);
    });
  });

  group('parser gaps that used to prompt every time', () {
    test(r'an assignment from $(...) with spaces', () {
      expect(_bash(r'X=$(ls -d ~/.pub-cache/x); grep -n a $X/b.dart'), isTrue);
    });

    test('command -v and simple waits are harmless', () {
      expect(_bash('command -v claude'), isTrue);
      expect(_bash('sleep 2 && echo done'), isTrue);
      // `command` still strips as a wrapper for anything else.
      expect(_bash('command rm -rf build'), isNull);
    });
  });

  test('the Host passes the project folder as the root', () async {
    final dir = await Directory.systemTemp.createTemp('cf_redirect');
    addTearDown(() => dir.delete(recursive: true));
    final store = PermissionStore(File('${dir.path}/permissions.json'));
    await store.add(
      PermissionRule(
        id: 'r1',
        pattern: 'Bash(cat *)',
        allow: true,
        projectId: 'p1',
        createdAt: DateTime.utc(2026),
      ),
    );
    final handler = HostPermissionHandler(store: store);
    var asked = 0;
    // Git Bash on Windows takes `C:/x`; `\` would be an escape.
    final shellDir = dir.path.replaceAll(r'\', '/');
    final ok = await handler.decide(
      toolName: 'Bash',
      description: jsonEncode({
        'command': "cat > $shellDir/lib/a.dart <<'EOF'\nx\nEOF",
      }),
      projectId: 'p1',
      workingDirectory: dir.path,
      ask: (_) async {
        asked++;
        return (
          approved: false,
          remember: PermissionRemember.none,
          rules: const <String>[],
        );
      },
    );
    expect(ok, isTrue);
    expect(asked, 0);
  });

  test(
    'resolves local variable and \$PWD redirects safely inside project or /tmp',
    () {
      final dir = Directory.systemTemp.createTempSync('cf-redir-vars-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final rules = [
        PermissionRule(
          id: 'm',
          pattern: 'Bash(maestro *)',
          allow: true,
          createdAt: DateTime.utc(2026),
        ),
        PermissionRule(
          id: 'f',
          pattern: 'Bash(flutter *)',
          allow: true,
          createdAt: DateTime.utc(2026),
        ),
        PermissionRule(
          id: 'g',
          pattern: 'Bash(grep *)',
          allow: true,
          createdAt: DateTime.utc(2026),
        ),
        PermissionRule(
          id: 'e',
          pattern: 'Bash(echo *)',
          allow: true,
          createdAt: DateTime.utc(2026),
        ),
      ];
      bool? eval(String cmd) => PermissionRuleMatcher.evaluate(
        rules,
        'Bash',
        {'command': cmd},
        root: dir.path,
        home: '/Users/me',
      );

      // Local vars pointing into $PWD/build and /tmp auto-approve.
      expect(
        eval(
          r'B=$PWD/build/sim_replay_test; D=86610C46; '
          r'(nohup maestro --device $D test a.yaml > $B/maestro.log 2>&1 &); '
          r'flutter test a_test.dart -d $D > $B/test.log 2>&1; '
          r'grep "DEBUG" $B/test.log',
        ),
        isTrue,
      );
      expect(eval(r'OUT=/tmp/probe; echo hi > $OUT/a.log'), isTrue);

      // Unsafe targets, reassignments, cd outside root, and unknown vars fail closed.
      expect(eval(r'B=~/.ssh; echo x > $B/authorized_keys'), isNull);
      expect(eval(r'B=/tmp/ok; B=/etc; echo x > $B/passwd'), isNull);
      expect(eval(r'B=$PWD/../outside; echo x > $B/x'), isNull);
      expect(eval(r'cd /etc && echo x > $PWD/passwd'), isNull);
      expect(eval(r'echo x > $UNKNOWN/out.log'), isNull);
    },
  );
}
