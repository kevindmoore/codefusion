@TestOn('windows')
library;

import 'dart:io';

import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/permission_suggester.dart';
import 'package:codefusion_host/src/permissions/symlink_resolver.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

PermissionRule _rule(String pattern, {bool allow = true}) => PermissionRule(
  id: pattern,
  pattern: pattern,
  allow: allow,
  createdAt: DateTime.utc(2026),
);

void main() {
  late String project; // C:\...\project, as the Host and Claude send it.
  late String slashed; // C:/.../project, as rules and Git Bash write it.

  setUp(() {
    final tmp = Directory.systemTemp.createTempSync('cf_winpath_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    project = '${tmp.resolveSymbolicLinksSync()}\\project';
    slashed = project.replaceAll(r'\', '/');
    Directory('$project\\lib').createSync(recursive: true);
  });

  bool? file(String tool, String path, List<PermissionRule> rules) =>
      PermissionRuleMatcher.evaluate(rules, tool, {
        'file_path': path,
      }, root: project);

  test('a backslash path matches a rule written with either separator', () {
    expect(
      file('Edit', '$project\\lib\\a.dart', [_rule('Edit($slashed/**)')]),
      isTrue,
    );
    expect(
      file('Edit', '$project\\lib\\a.dart', [_rule('Edit($project\\**)')]),
      isTrue,
    );
    expect(
      file('Edit', '$project\\lib\\a.dart', [_rule('Edit($slashed/test/**)')]),
      isNull,
    );
  });

  test('a deny rule ignores case, as Windows does', () {
    final rules = [
      _rule('Read($slashed/lib/**)', allow: false),
      _rule('Read($slashed/**)'),
    ];
    expect(
      file('Read', '${project.toUpperCase()}\\LIB\\a.dart', rules),
      isFalse,
    );
  });

  test('.. never satisfies an allow rule, and stops at the drive', () {
    final rules = [_rule('Read($slashed/**)')];
    expect(file('Read', '$project\\lib\\..\\..\\secret.txt', rules), isNull);
    final deny = [_rule('Read(C:/secret/**)', allow: false), _rule('Read')];
    expect(file('Read', r'C:\a\..\..\..\secret\x', deny), isFalse);
  });

  test('resolved paths use / and keep the form they were given in', () {
    expect(
      SymlinkResolver.resolve('$project\\lib\\a.dart'),
      '$slashed/lib/a.dart',
    );
    expect(SymlinkResolver.resolve('/tmp/cf_none/x'), '/tmp/cf_none/x');
  });

  test('a shell redirect into the project with C:/ needs no rule', () {
    bool? bash(String command) => PermissionRuleMatcher.evaluate(
      [_rule('Bash(echo *)')],
      'Bash',
      {'command': command},
      root: project,
    );
    expect(bash('echo x > $slashed/lib/out.txt'), isTrue);
    expect(bash(r'echo x > $PWD/lib/out.txt'), isTrue);
    expect(bash('cd $slashed/lib && echo x > out.txt'), isTrue);
  });

  test('a remembered file rule is written with /', () {
    final s = PermissionSuggester.suggest('Edit', {
      'file_path': '$project\\lib\\a.dart',
    });
    expect(s.exact, 'Edit($slashed/lib/a.dart)');
    expect(s.broad, 'Edit($slashed/lib/**)');
  });
}
