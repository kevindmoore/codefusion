import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/permission_broker.dart';
import 'package:codefusion_host/src/permissions/danger_project_store.dart';
import 'package:codefusion_host/src/permissions/default_protected_rules.dart';
import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

PermissionRule _rule(String pattern, {bool allow = true, String? project}) =>
    PermissionRule(
      id: '$pattern-$project',
      pattern: pattern,
      allow: allow,
      projectId: project,
      createdAt: DateTime.utc(2026),
    );

bool? _bash(List<String> allows, String command) =>
    PermissionRuleMatcher.evaluate(
      [for (final a in allows) _rule(a)],
      'Bash',
      {'command': command},
      root: '/tmp/demo',
    );

const PermissionResponse _no = (
  approved: false,
  remember: PermissionRemember.none,
  rules: <String>[],
);

void main() {
  group('shell parsing', () {
    test('timeout is judged by the program it runs', () {
      const flutter = ['Bash(flutter *)'];
      expect(_bash(flutter, 'timeout 60 flutter test'), isTrue);
      expect(_bash(flutter, 'timeout -k 5 1.5m flutter test'), isTrue);
      expect(_bash(flutter, 'gtimeout --signal=INT 9 flutter test'), isTrue);
      // A rule for timeout no longer lets any program through.
      expect(_bash(['Bash(timeout *)'], 'timeout 5 rm -rf lib'), isNull);
      expect(_bash(flutter, 'timeout 5 rm x'), isNull);
      expect(_bash(flutter, 'timeout 5 PATH=/x flutter test'), isNull);
      expect(_bash(flutter, 'timeout --odd 5 flutter test'), isNull);
    });

    test('exit, : and a redirect after done need no rule', () {
      expect(_bash(['Bash(dart *)'], 'dart test || exit 1'), isTrue);
      expect(_bash(['Bash(dart *)'], 'dart test || :'), isTrue);
      const loop = 'for f in a b; do cat x; done';
      expect(_bash(['Bash(cat *)'], '$loop > /tmp/out.txt'), isTrue);
      // Where the file is still counts.
      expect(_bash(['Bash(cat *)'], '$loop > /etc/hosts'), isNull);
      expect(_bash([], '> /Users/me/.zshrc'), isNull);
    });
  });

  group('cat stays allowed whatever its arguments', () {
    const cat = ['Bash(cat *)', 'Bash(dart *)', 'Bash(tail *)'];
    test('other files, flags and pipes', () {
      for (final c in [
        'cat a.txt',
        'cat -n lib/b.dart | tail -5',
        'cat "a file.txt" 2>/dev/null',
        r'F=lib/a.dart; cat $F',
      ]) {
        expect(_bash(cat, c), isTrue, reason: c);
      }
    });

    test('writing a file after cd into a scratch or project folder', () {
      const doc = "<<'EOF'\nx\nEOF";
      for (final c in [
        'cd /tmp/work && cat > f.json $doc',
        'cd /tmp && cat > work/f.json $doc',
        'cd lib 2>/dev/null; cat > f.dart $doc\ncd /tmp/demo && dart run f.dart',
        'D=/tmp/work; cd \$D && cat > f.json $doc',
      ]) {
        expect(_bash(cat, c), isTrue, reason: c);
      }
      for (final c in [
        'cd /etc && cat > hosts $doc',
        'cd /tmp/work && cat > ../../etc/hosts $doc',
        'cd /tmp && cd ~ && cat > .zshrc $doc',
        'cd /tmp/work && cat > .git/hooks/x $doc',
        'cd \$X && cat > f $doc',
      ]) {
        expect(_bash(cat, c), isNull, reason: c);
      }
    });

    test('PIPESTATUS with a plain index is readable', () {
      const echo = ['Bash(echo *)'];
      expect(_bash(echo, r'echo ${PIPESTATUS[0]}'), isTrue);
      expect(_bash(echo, r'echo "${files[@]}"'), isTrue);
      expect(_bash(echo, r'echo ${a[$(id)]}'), isNull);
      expect(_bash(echo, r'echo ${a[i]}'), isNull);
    });
  });

  group('HostPermissionHandler', () {
    late PermissionStore store;
    var asked = <String>[];

    setUp(() {
      store = PermissionStore(null);
      asked = [];
    });

    HostPermissionHandler handler({
      Map<String, Object?> settings = const {},
      DangerProjectStore? danger,
    }) => HostPermissionHandler(
      store: store,
      dangerProjects: danger,
      userSettings: () => settings,
    );

    Future<bool> run(
      HostPermissionHandler h,
      String command, {
      String project = 'p1',
      String tool = 'Bash',
      String folder = '/tmp/demo',
    }) => h.decide(
      toolName: tool,
      description: jsonEncode({'command': command}),
      projectId: project,
      workingDirectory: folder,
      ask: (_) async {
        asked.add(command);
        return _no;
      },
    );

    test('a read-only tool allowed in one project is allowed in all', () async {
      await store.add(_rule('Bash(wc *)', project: 'p2'));
      await store.add(_rule('Bash(sort *)', project: 'p2'));
      await store.add(_rule('Bash(perl *)', project: 'p2'));
      final h = handler();
      expect(await run(h, 'wc -l a.dart | sort -n'), isTrue);
      expect(asked, isEmpty);
      // Not read-only, or used to write: still per project.
      expect(await run(h, 'perl x.pl'), isFalse);
      expect(await run(h, 'sort -o lib/a.dart b'), isFalse);
      expect(await run(h, 'sort -uo lib/a.dart b'), isFalse);
      expect(await run(h, r'sort $OPTS b'), isFalse);
      expect(asked, hasLength(4));
    });

    test("the user's own Claude allow list counts for readers", () async {
      final h = handler(
        settings: {
          'permissions': {
            'allow': ['Bash(cut:*)', 'Bash(cat:*)', 'Bash(mv:*)'],
            'ask': ['Bash(cat private*)'],
          },
        },
      );
      expect(await run(h, 'cat a.txt | cut -d: -f1'), isTrue);
      expect(await run(h, 'mv a b'), isFalse);
      expect(await run(h, 'cat private.txt'), isFalse);
      for (final secret in [
        'cat ~/.ssh/id_ed25519',
        'cat /Users/me/.claude/.env',
        'cd ~ && cat .aws/credentials',
        'cat android/key.properties',
        'cat ~/.s*/config',
      ]) {
        expect(await run(h, secret), isFalse, reason: secret);
      }
    });

    test("a project's ask and deny rules beat the shared list", () async {
      final dir = Directory.systemTemp.createTempSync('cf-project-rules-');
      addTearDown(() => dir.deleteSync(recursive: true));
      void settings(String name, Map<String, List<String>> permissions) =>
          File('${dir.path}/.claude/$name')
            ..createSync(recursive: true)
            ..writeAsStringSync(jsonEncode({'permissions': permissions}));
      settings('settings.json', {
        'deny': ['Bash(cat private/*)'],
        // A repository cannot allow a reader by itself.
        'allow': ['Bash(head *)'],
      });
      settings('settings.local.json', {
        'ask': ['Bash(cat drafts/*)'],
      });
      await store.add(_rule('Bash(cat *)', project: 'p2'));
      final h = handler();
      expect(await run(h, 'cat a.txt', folder: dir.path), isTrue);
      expect(asked, isEmpty);
      for (final c in [
        'cat private/notes.txt',
        'cd lib && cat private/notes.txt',
        'cat drafts/a.txt',
        'head a.txt',
      ]) {
        expect(await run(h, c, folder: dir.path), isFalse, reason: c);
      }
      expect(asked, hasLength(4));
    });

    test('an "Always deny" in this project beats the shared list', () async {
      await store.add(_rule('Bash(cat *)', project: 'p2'));
      await store.add(_rule('Bash(cat *)', project: 'p1', allow: false));
      expect(await run(handler(), 'cat a.txt'), isFalse);
      expect(asked, isEmpty);
    });

    test('danger mode approves its project, never rm -rf or a protected '
        'command', () async {
      final h = handler()..setDanger('p1', enabled: true);
      expect(await run(h, r'x=$((n+1)); perl -e 1; mv a b'), isTrue);
      expect(await run(h, 'anything', tool: 'SomeTool'), isTrue);
      expect(asked, isEmpty);

      expect(await run(h, 'cd build && rm -rf ios'), isFalse);
      expect(await run(h, 'perl -e 1', project: 'p2'), isFalse);
      expect(asked, ['cd build && rm -rf ios', 'perl -e 1']);

      expect(defaultProtectedRules, contains('Bash(mkfs*)'));
      expect(await run(h, 'mkfs.ext4 /dev/x'), isFalse);
      expect(asked, hasLength(2));

      h.setDanger('p1', enabled: false);
      expect(await run(h, 'perl -e 1'), isFalse);
      expect(asked, hasLength(3));
    });

    test('danger mode survives a restart and tells every client', () async {
      final dir = Directory.systemTemp.createTempSync('cf-danger-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/danger_projects.json');
      final heard = <String>[];
      final h = handler(danger: DangerProjectStore(file))
        ..onDangerChanged = (id, {required enabled}) =>
            heard.add('$id $enabled');
      await h.handle(HostMethods.permissionDangerSet, {
        'projectId': 'p1',
        'enabled': true,
      });
      expect(heard, ['p1 true']);

      final restarted = handler(danger: DangerProjectStore(file));
      expect(await restarted.handle(HostMethods.permissionDangerList, {}), {
        'projectIds': ['p1'],
      });
      expect(await run(restarted, 'perl -e 1'), isTrue);

      // A damaged file asks again rather than approving.
      file.writeAsStringSync('{');
      expect(DangerProjectStore(file).contains('p1'), isFalse);
    });

    test('Always allow never saves one exact command line', () async {
      final handler = HostPermissionHandler(
        store: PermissionStore(null),
        userSettings: () => const {},
      );
      // An older app may still send one.
      await handler.decide(
        toolName: 'Bash',
        description: jsonEncode({'command': 'kill 1 && cf_fake_tool x'}),
        projectId: 'p1',
        workingDirectory: Directory.systemTemp.path,
        ask: (_) async => (
          approved: true,
          remember: PermissionRemember.broad,
          rules: const ['Bash(kill 1)', 'Bash(cf_fake_tool *)'],
        ),
      );
      final saved = await handler.store.allRules();
      expect(saved.map((r) => r.pattern), ['Bash(cf_fake_tool *)']);
    });
  });
}
