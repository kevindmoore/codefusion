import 'package:core/io.dart';
import 'package:test/test.dart';

void main() {
  group('home', () {
    test('macOS/Linux use HOME', () {
      final env = PlatformEnv(
        environment: {'HOME': '/Users/me'},
        isWindows: false,
      );
      expect(env.home, '/Users/me');
      expect(env.dataDir, '/Users/me/.codefusion');
    });

    test('Windows uses USERPROFILE, not a Git Bash HOME', () {
      final env = PlatformEnv(
        environment: {'HOME': '/c/Users/me', 'USERPROFILE': r'C:\Users\me'},
        isWindows: true,
      );
      expect(env.home, r'C:\Users\me');
      expect(env.dataDir, r'C:\Users\me\.codefusion');
      expect(
        env.inHome(['.claude', 'settings.json']),
        r'C:\Users\me\.claude\settings.json',
      );
    });

    test('Windows falls back to HOMEDRIVE + HOMEPATH', () {
      final env = PlatformEnv(
        environment: {'HOMEDRIVE': 'D:', 'HOMEPATH': r'\Users\me'},
        isWindows: true,
      );
      expect(env.home, r'D:\Users\me');
    });

    test('CODEFUSION_DATA_DIR overrides the data folder', () {
      final env = PlatformEnv(
        environment: {'HOME': '/h', 'CODEFUSION_DATA_DIR': '/tmp/cf'},
        isWindows: false,
      );
      expect(env.dataDir, '/tmp/cf');
    });
  });

  group('findExecutable', () {
    test('macOS searches PATH split on ":"', () {
      final env = PlatformEnv(
        environment: {'PATH': '/usr/bin:/opt/homebrew/bin'},
        isWindows: false,
        isExecutableFile: (p) => p == '/opt/homebrew/bin/claude',
      );
      expect(env.findExecutable('claude'), '/opt/homebrew/bin/claude');
      expect(env.findExecutable('codex'), isNull);
      expect(env.resolveExecutable('codex'), 'codex');
    });

    test('Windows finds npm .cmd shims through PATHEXT', () {
      final env = PlatformEnv(
        environment: {
          'PATH': r'C:\Windows;C:\Users\me\AppData\Roaming\npm',
          'PATHEXT': '.COM;.EXE;.BAT;.CMD',
        },
        isWindows: true,
        isExecutableFile: (p) =>
            p == r'C:\Users\me\AppData\Roaming\npm\codex.cmd',
      );
      expect(
        env.findExecutable('codex'),
        r'C:\Users\me\AppData\Roaming\npm\codex.cmd',
      );
    });

    test('Windows prefers .exe over .cmd (PATHEXT order) in one folder', () {
      final env = PlatformEnv(
        environment: {'PATH': r'C:\tools', 'PATHEXT': '.EXE;.CMD'},
        isWindows: true,
        isExecutableFile: (p) =>
            p == r'C:\tools\claude.exe' || p == r'C:\tools\claude.cmd',
      );
      expect(env.findExecutable('claude'), r'C:\tools\claude.exe');
    });

    test('extra folders are searched after PATH', () {
      final env = PlatformEnv(
        environment: {'PATH': '/usr/bin'},
        isWindows: false,
        isExecutableFile: (p) => p == '/home/me/.local/bin/agy',
      );
      expect(
        env.findExecutable('agy', extraDirs: ['/home/me/.local/bin']),
        '/home/me/.local/bin/agy',
      );
    });

    test('a path is checked as given, with PATHEXT on Windows', () {
      final env = PlatformEnv(
        environment: const {},
        isWindows: true,
        isExecutableFile: (p) => p == r'C:\x\agy.exe',
      );
      expect(env.findExecutable(r'C:\x\agy'), r'C:\x\agy.exe');
      expect(env.isPath('agy'), isFalse);
    });
  });
}
