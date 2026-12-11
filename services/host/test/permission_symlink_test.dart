import 'dart:io';

import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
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
  late Directory tmp;
  late String project;
  late String secrets;

  setUp(() {
    // Resolved, so the test does not depend on /var -> /private/var. Not
    // under the system temp: on Linux that is /tmp, which redirects may
    // write to freely, so the "secrets" folder would count as safe.
    final base = Directory('${Directory.current.path}/.dart_tool')
      ..createSync(recursive: true);
    // With `/` on Windows too: the shell commands below use these paths,
    // and Git Bash reads `\` as an escape.
    final real = base.createTempSync('cf_symlink_').resolveSymbolicLinksSync();
    tmp = Directory(Platform.isWindows ? real.replaceAll(r'\', '/') : real);
    project = '${tmp.path}/project';
    secrets = '${tmp.path}/home/.ssh';
    Directory('$project/lib').createSync(recursive: true);
    Directory(secrets).createSync(recursive: true);
    File('$secrets/id_rsa').writeAsStringSync('key');
    File('$project/lib/a.dart').writeAsStringSync('');
    Link('$project/keys').createSync(secrets);
    // Points at a file that does not exist yet.
    Link('$project/dangling').createSync('$secrets/new_key');
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  bool? file(
    String tool,
    String path,
    List<PermissionRule> rules, {
    String? root,
  }) => PermissionRuleMatcher.evaluate(
    rules,
    tool,
    {'file_path': path},
    home: '${tmp.path}/home',
    root: root ?? project,
  );

  group('a file allow rule does not reach through a symlink', () {
    test('reading or writing through a linked folder asks', () {
      final rules = [_rule('Read($project/**)'), _rule('Write($project/**)')];
      expect(file('Read', '$project/lib/a.dart', rules), isTrue);
      expect(file('Read', '$project/keys/id_rsa', rules), isNull);
      expect(file('Write', '$project/keys/authorized_keys', rules), isNull);
    });

    test('a new file through a dangling link asks', () {
      final rules = [_rule('Write($project/**)')];
      expect(file('Write', '$project/dangling', rules), isNull);
      expect(file('Write', '$project/lib/new.dart', rules), isTrue);
    });

    test('a relative path through a link asks', () {
      final rules = [_rule('Read(**)')];
      expect(file('Read', 'lib/a.dart', rules), isTrue);
      expect(file('Read', 'keys/id_rsa', rules), isNull);
    });

    test('a link that stays inside the rule folder is fine', () {
      Link('$project/src').createSync('$project/lib');
      final rules = [_rule('Edit($project/**)')];
      expect(file('Edit', '$project/src/a.dart', rules), isTrue);
    });

    test('a rule written through a symlinked folder still covers it', () {
      Link('${tmp.path}/alias').createSync(project);
      final rules = [_rule('Edit(${tmp.path}/alias/**)')];
      expect(file('Edit', '${tmp.path}/alias/lib/a.dart', rules), isTrue);
    });
  });

  test('a deny rule matches the resolved path too', () {
    final rules = [
      _rule('Read(${tmp.path}/home/.ssh/**)', allow: false),
      _rule('Read($project/**)'),
    ];
    expect(file('Read', '$project/keys/id_rsa', rules), isFalse);
  });

  test('a redirect through a symlink out of the project asks', () {
    final rules = [_rule('Bash(echo *)')];
    bool? bash(String command) => PermissionRuleMatcher.evaluate(
      rules,
      'Bash',
      {'command': command},
      root: project,
    );
    expect(bash('echo x > lib/out.txt'), isTrue);
    expect(bash('echo x > $project/lib/out.txt'), isTrue);
    expect(bash('echo x > keys/authorized_keys'), isNull);
    expect(bash('echo x > $project/keys/authorized_keys'), isNull);
    expect(bash('echo x > dangling'), isNull);
  });

  test('SymlinkResolver resolves the deepest existing folder', () {
    expect(
      SymlinkResolver.resolve('$project/keys/not/yet/there'),
      '$secrets/not/yet/there',
    );
    expect(SymlinkResolver.resolve('relative/path'), isNull);
  });
}
