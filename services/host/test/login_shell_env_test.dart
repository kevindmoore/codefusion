import 'package:test/test.dart';

import '../bin/src/login_shell_env.dart';
import 'fake_router_process.dart';

void main() {
  group('LoginShellEnv.merge', () {
    test('login shell PATH first, then current, then missing fallbacks', () {
      final path = LoginShellEnv.merge(
        loginPath: '/Users/me/.local/bin:/opt/homebrew/bin:/usr/bin',
        currentPath: '/usr/bin:/bin:/usr/sbin:/sbin',
        home: '/Users/me',
      );
      expect(path.split(':'), [
        '/Users/me/.local/bin',
        '/opt/homebrew/bin',
        '/usr/bin',
        '/bin',
        '/usr/sbin',
        '/sbin',
        '/opt/homebrew/sbin',
        '/usr/local/bin',
      ]);
    });

    test('without a login shell PATH adds the common install folders', () {
      final path = LoginShellEnv.merge(
        loginPath: null,
        currentPath: '/usr/bin:/bin:/usr/sbin:/sbin',
        home: '/Users/me',
      );
      expect(
        path,
        startsWith('/usr/bin:/bin:/usr/sbin:/sbin:/Users/me/.local/bin'),
      );
      expect(path.split(':'), contains('/opt/homebrew/bin'));
      expect(path.split(':'), contains('/usr/local/bin'));
    });

    test('drops blanks and duplicates', () {
      final path = LoginShellEnv.merge(
        loginPath: ' /a ::/a:/b',
        currentPath: '/b:',
        home: '',
      );
      expect(path.split(':').take(2), ['/a', '/b']);
      expect(path.split(':').where((d) => d.isEmpty), isEmpty);
    });
  });

  group('LoginShellEnv.extract', () {
    test('finds the PATH among login banner output', () {
      expect(
        LoginShellEnv.extract(
          'Welcome!\n__CF_PATH_START__/x:/y__CF_PATH_END__',
        ),
        '/x:/y',
      );
    });

    test('null without markers or with an empty PATH', () {
      expect(LoginShellEnv.extract('/x:/y'), isNull);
      expect(LoginShellEnv.extract('__CF_PATH_START____CF_PATH_END__'), isNull);
    });
  });

  test('zsh and bash run as interactive login shells', () {
    expect(LoginShellEnv.shellArgs('/bin/zsh').take(3), ['-i', '-l', '-c']);
    expect(LoginShellEnv.shellArgs('/opt/homebrew/bin/bash').first, '-i');
    expect(LoginShellEnv.shellArgs('/opt/homebrew/bin/fish').take(2), [
      '-l',
      '-c',
    ]);
  });

  test('output held open after the shell exits times out', () async {
    final proc = FakeRouterProcess(
      stdout: '__CF_PATH_START__/x__CF_PATH_END__',
      holdOutput: true,
    );
    final sw = Stopwatch()..start();
    final path = await LoginShellEnv.read(
      shell: '/bin/zsh',
      timeout: const Duration(milliseconds: 100),
      start: (_, _) async => proc,
    );
    expect(path, isNull);
    expect(proc.killed, isNotEmpty);
    expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
  });

  // The Host skips the login shell on Windows: it inherits the user's PATH.
  test('reads a PATH from a real shell', testOn: '!windows', () async {
    final path = await LoginShellEnv.read(shell: '/bin/sh');
    expect(path, isNotNull);
    expect(path, contains('/usr/bin'));
  });

  group('LoginShellEnv.plan', () {
    test('relaunches by default, with no flag', () {
      final p = LoginShellEnv.plan(
        ['--x'],
        {'PATH': '/usr/bin'},
        isWindows: false,
      );
      expect(p.relaunch, isTrue);
      expect(p.args, ['--x']);
    });

    test('the old --login-path flag is still accepted and removed', () {
      final p = LoginShellEnv.plan(
        ['--login-path', '--x'],
        {},
        isWindows: false,
      );
      expect(p.relaunch, isTrue);
      expect(p.args, ['--x']);
    });

    test('never on Windows, which has no login shell', () {
      final p = LoginShellEnv.plan(['--x'], {}, isWindows: true);
      expect(p.relaunch, isFalse);
      expect(p.args, ['--x']);
    });

    test('not again once resolved (by the relaunch or the app)', () {
      final p = LoginShellEnv.plan([], {LoginShellEnv.resolvedVar: '1'});
      expect(p.relaunch, isFalse);
    });

    test('--no-login-path keeps the PATH it was started with', () {
      final p = LoginShellEnv.plan(['--no-login-path', '--x'], {});
      expect(p.relaunch, isFalse);
      expect(p.args, ['--x']);
    });
  });

  test('describe names the PATH and where it came from', () {
    expect(
      LoginShellEnv.describe({
        'PATH': '/opt/homebrew/bin:/usr/bin',
        LoginShellEnv.resolvedVar: '1',
        LoginShellEnv.sourceVar: 'login-shell',
      }),
      'tool PATH (from the login shell): /opt/homebrew/bin:/usr/bin',
    );
    expect(
      LoginShellEnv.describe({
        'PATH': '/usr/bin',
        LoginShellEnv.resolvedVar: '1',
      }),
      contains('resolved by the app'),
    );
  });
}
