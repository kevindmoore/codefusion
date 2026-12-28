import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/permissions/default_protected_rules.dart';
import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:codefusion_host/src/permissions/permission_suggester.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

PermissionRule _rule(String pattern, {bool allow = true}) => PermissionRule(
  id: pattern,
  pattern: pattern,
  allow: allow,
  createdAt: DateTime.utc(2026),
);

bool? _bash(
  String command, {
  List<String> allows = const [],
  List<String> denies = const [],
  String root = '/Users/me/app',
}) => PermissionRuleMatcher.evaluate(
  [
    for (final a in allows) _rule(a),
    for (final d in denies) _rule(d, allow: false),
  ],
  'Bash',
  {'command': command},
  home: '/Users/me',
  root: root,
);

/// None of these may run unasked, in danger mode either.
const _elsewhere = [
  'rm -rf build',
  'rm -rf ~/x',
  'rm -rf /Users/me/x',
  'rm -rf /tmp',
  'rm -rf /tmp/',
  'rm -rf /tmp/.',
  'rm -rf /tmp/*',
  'rm -rf /tmp/./*',
  'rm -rf /tmp//*',
  'rm -rf /tmp/cf-a/.*',
  'rm -rf /tmp/*/cf-a',
  'rm -rf /tmp/../Users/me',
  'rm -rf /tmp/cf-a/../../Users',
  'rm -rf /tmpfiles/x',
  'rm -rf /tmp/cf-a /Users/me/x',
  'rm -rf /tmp/cf-a build',
  r'rm -rf /tmp/$X',
  r'rm -rf /tmp/cf-a$(echo /../../Users)',
  r'rm -rf /tmp/{cf-a,../Users}',
  r'rm -rf /tmp/cf\ a',
  'sudo rm -rf /tmp/cf-a',
  'cd /tmp/cf-a && rm -rf x',
  'ln -s /Users/me /tmp/cf-a; rm -rf /tmp/cf-a/x',
  'rm -rf /tmp/cf-a; rm -rf build',
  "rm -rf /tmp/cf-a; bash <<'EOF'\nrm -rf /Users/me/x\nEOF",
  "rm -rf /tmp/cf-a; bash <<'EOF'\nrm -rf /tmp/cf-a/../../Users\nEOF",
  "rm -rf /tmp/cf-a; bash <<'EOF'\nrm -rf /tmp/cf-a ~/x\nEOF",
  'rm -rf /tmp/cf-a; sh -c "rm -rf build"',
];

const _temp = [
  'rm -rf /tmp/cf-a',
  'rm -rf /tmp/cf-a/',
  'rm -rf "/tmp/cf-a" /private/tmp/cf-b/c.txt',
  'rm -r -f -- /tmp/cf-a/b 2>/dev/null',
  'rm -rf /tmp/cf-a/* 2>&1',
  'cd lib && rm -rf /tmp/cf-a',
];

void main() {
  test('mv, chmod and kill can be allowed for any arguments', () {
    const allows = ['Bash(mv *)', 'Bash(chmod *)', 'Bash(kill *)'];
    for (final c in ['mv a b', 'chmod +x tool/x.sh', 'kill -USR2 64018']) {
      expect(_bash(c), isNull, reason: c);
      expect(_bash(c, allows: allows), isTrue, reason: c);
      final s = PermissionSuggester.suggest('Bash', {'command': c});
      expect(s.segmentRules, ['Bash(${c.split(' ').first} *)'], reason: c);
      expect(s.note, isNull, reason: c);
    }
    expect(
      _bash(
        'chmod -R 777 /',
        allows: allows,
        denies: [...defaultProtectedRules],
      ),
      isFalse,
    );
    // Not the ones Kevin wants asked about.
    expect(_bash('rm a', allows: ['Bash(rm *)']), isNull);
    expect(_bash('pkill dart', allows: ['Bash(pkill *)']), isNull);
  });

  test('rm runs without asking only on temporary files', () {
    for (final c in [..._temp, 'rm /tmp/cf-a.txt']) {
      expect(_bash(c), isTrue, reason: c);
    }
    const allows = ['Bash(rm *)', 'Bash(ln *)'];
    for (final c in [..._elsewhere, 'rm a.txt', 'rm -f /tmp/a > ~/.zshrc']) {
      expect(_bash(c, allows: allows), isNull, reason: c);
    }
    expect(_bash('rm -rf /tmp/cf-a', denies: ['Bash(rm *)']), isFalse);
  });

  test('the rule that protects the disk still does, except in /tmp', () {
    const denies = [removeBelowRootRule];
    expect(defaultProtectedRules, contains(removeBelowRootRule));
    for (final c in _temp) {
      expect(_bash(c, denies: denies), isTrue, reason: c);
    }
    for (final c in [
      'rm -rf /',
      'rm -rf /*',
      'rm -rf /Users/me/x',
      'rm -rf /tmp/*',
      'rm -rf /tmp/cf-a /Users/me/x',
      'rm -rf /tmp/cf-a; rm -rf /Users/me/x',
      'rm -rf /tmp/cf-a && cd x && rm -rf /Users',
    ]) {
      expect(_bash(c, denies: denies), isFalse, reason: c);
    }
  });

  test('a project that lives in /tmp is not temporary', () {
    for (final c in [
      'rm -rf /tmp/demo',
      'rm -rf /tmp/demo/lib',
      'rm -rf /private/tmp/demo/lib',
      'rm -rf /tmp/work',
      'rm -rf /tmp/work/*',
    ]) {
      final root = c.contains('work') ? '/tmp/work/demo' : '/tmp/demo';
      expect(_bash(c, root: root), isNull, reason: c);
    }
    expect(_bash('rm -rf /tmp/demo2', root: '/tmp/demo'), isTrue);
  }, testOn: 'mac-os');

  test('a link in /tmp that leads elsewhere still asks', () {
    final dir = Directory('/tmp').createTempSync('cf-link-');
    addTearDown(() => dir.deleteSync(recursive: true));
    Link('${dir.path}/out').createSync(Directory.current.path);
    expect(_bash('rm -rf ${dir.path}/out/lib'), isNull);
    expect(_bash('rm -rf ${dir.path}/out/*'), isNull);
    expect(_bash('rm -rf ${dir.path}/in/lib'), isTrue);
  }, testOn: '!windows');

  test('the prompt offers the rest and leaves the temporary rm out', () {
    final s = PermissionSuggester.suggest('Bash', {
      'command': 'rm -rf /tmp/cf-a && dart test',
    }, root: '/Users/me/app');
    expect(s.segmentRules, ['Bash(dart *)']);
    expect(s.alreadyAllowed, isEmpty);
    expect(s.note, isNull);
  });

  test('danger mode runs rm -rf unasked only in /tmp', () async {
    final h = HostPermissionHandler(
      store: PermissionStore(null),
      userSettings: () => const {},
    )..setDanger('p1', enabled: true);
    // The user says no, so only what runs unasked is approved. (Some are
    // refused by a protected rule before anyone is asked.)
    Future<bool> runs(String command) => h.decide(
      toolName: 'Bash',
      description: jsonEncode({'command': command}),
      projectId: 'p1',
      workingDirectory: '/Users/me/app',
      ask: (_) async => (
        approved: false,
        remember: PermissionRemember.none,
        rules: const <String>[],
      ),
    );

    for (final c in [..._temp, for (final t in _temp) '$t; perl -e 1']) {
      expect(await runs(c), isTrue, reason: c);
    }
    for (final c in _elsewhere) {
      expect(await runs(c), isFalse, reason: c);
    }
  });
}
