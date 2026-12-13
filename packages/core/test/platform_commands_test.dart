import 'dart:io';

import 'package:core/io.dart';
import 'package:test/test.dart';

/// Records each command and answers with [stdout] / [exitCode].
class _Runner {
  _Runner({this.stdout = ''});

  String stdout;
  int exitCode = 0;
  final calls = <(String, List<String>)>[];

  Future<ProcessResult> call(String exe, List<String> args) async {
    calls.add((exe, args));
    return ProcessResult(1, exitCode, stdout, '');
  }
}

PlatformCommands _windows(_Runner run) => PlatformCommands.forPlatform(
  env: PlatformEnv(
    environment: {'SystemRoot': r'C:\Windows', 'USERPROFILE': r'C:\Users\me'},
    isWindows: true,
  ),
  run: run.call,
);

PlatformCommands _mac(_Runner run) => PlatformCommands.forPlatform(
  env: PlatformEnv(environment: {'HOME': '/Users/me'}, isWindows: false),
  run: run.call,
  isMacOS: true,
);

/// Records compare lists by identity, so the parts are compared instead.
void _expectCommand(
  (String, List<String>) actual,
  String exe,
  List<String> args,
) {
  expect(actual.$1, exe);
  expect(actual.$2, args);
}

void main() {
  group('forPlatform', () {
    test('picks the Windows or POSIX commands', () {
      expect(_windows(_Runner()), isA<WindowsCommands>());
      expect(_mac(_Runner()), isA<PosixCommands>());
    });
  });

  group('openUrl', () {
    test('macOS uses open', () async {
      final run = _Runner();
      expect(
        await _mac(run).openUrl(Uri.parse('https://x.dev/a?b=1&c=2')),
        isTrue,
      );
      _expectCommand(run.calls.single, '/usr/bin/open', [
        'https://x.dev/a?b=1&c=2',
      ]);
    });

    test('Windows hands the link to rundll32, not cmd.exe', () async {
      final run = _Runner();
      final url = Uri.parse('https://x.dev/a?b=1&c=2');
      expect(await _windows(run).openUrl(url), isTrue);
      expect(run.calls.single.$1, r'C:\Windows\System32\rundll32.exe');
      expect(run.calls.single.$2, ['url.dll,FileProtocolHandler', '$url']);
    });

    test('only http and https links are opened', () async {
      final run = _Runner();
      expect(
        await _windows(run).openUrl(Uri.parse('file:///C:/x.exe')),
        isFalse,
      );
      expect(
        await _mac(run).openUrl(Uri.parse('javascript:alert(1)')),
        isFalse,
      );
      expect(run.calls, isEmpty);
    });
  });

  group('listeningPids', () {
    const netstat = '''

Active Connections

  Proto  Local Address          Foreign Address        State           PID
  TCP    0.0.0.0:135            0.0.0.0:0              LISTENING       1060
  TCP    127.0.0.1:7420         0.0.0.0:0              ABHÖREN         4242
  TCP    127.0.0.1:7420         127.0.0.1:51000        ESTABLISHED     4242
  TCP    127.0.0.1:51000        127.0.0.1:7420         ESTABLISHED     9999
  TCP    127.0.0.1:17420        0.0.0.0:0              LISTENING       5555
  TCP    [::1]:7420             [::]:0                 LISTENING       4243
''';

    test('Windows reads listeners from netstat in any language', () {
      expect(WindowsCommands.parseNetstat(netstat, 7420), [4242, 4243]);
    });

    test('Windows asks netstat for IPv4 and IPv6', () async {
      final run = _Runner(stdout: netstat);
      expect(await _windows(run).listeningPids(7420), [4242, 4243]);
      expect(run.calls.map((c) => c.$2.last), ['TCP', 'TCPv6']);
    });

    test('macOS uses lsof', () async {
      final run = _Runner(stdout: '4242\n4243\n');
      expect(await _mac(run).listeningPids(7420), [4242, 4243]);
      expect(run.calls.single.$1, '/usr/sbin/lsof');
    });

    test('a missing tool lists nothing', () async {
      final cmds = PlatformCommands.forPlatform(
        env: PlatformEnv(environment: const {}, isWindows: false),
        run: (_, _) => throw const ProcessException('lsof', []),
        isMacOS: true,
      );
      expect(await cmds.listeningPids(7420), isEmpty);
    });
  });

  group('processName', () {
    test('Windows reads tasklist CSV', () async {
      final run = _Runner(
        stdout: '"codefusion_host.exe","4242","Console","1","40,000 K"\r\n',
      );
      expect(await _windows(run).processName(4242), 'codefusion_host.exe');
      expect(run.calls.single.$2, ['/FI', 'PID eq 4242', '/FO', 'CSV', '/NH']);
    });

    test('Windows: no such process', () async {
      final run = _Runner(
        stdout: 'INFO: No tasks are running which match the criteria.\r\n',
      );
      expect(await _windows(run).processName(4242), isNull);
    });

    test('macOS uses ps', () async {
      final run = _Runner(stdout: 'S    /Apps/bin/codefusion_host\n');
      expect(await _mac(run).processName(1), '/Apps/bin/codefusion_host');
      expect(run.calls.single.$2, ['-p', '1', '-o', 'stat=', '-o', 'comm=']);
      run
        ..stdout = ''
        ..exitCode = 1;
      expect(await _mac(run).processName(1), isNull);
    });

    test('a zombie (exited, not yet collected) is no process', () async {
      final run = _Runner(stdout: 'Z    <defunct>\n');
      expect(await _mac(run).processName(1), isNull);
      expect(
        PosixCommands.parsePsStatComm('Ss   /Applications/My App/bin/x\n'),
        '/Applications/My App/bin/x',
      );
    });
  });

  group('isProgram', () {
    test('Windows ignores case and .exe', () {
      final cmds = _windows(_Runner());
      expect(
        cmds.isProgram(
          'CodeFusion_Host.EXE',
          r'C:\Program Files\CodeFusion\CodeFusionHost\bin\codefusion_host.exe',
        ),
        isTrue,
      );
      expect(cmds.isProgram('dart.exe', r'C:\x\codefusion_host.exe'), isFalse);
    });

    test('macOS compares file names', () {
      final cmds = _mac(_Runner());
      expect(
        cmds.isProgram('/a/b/codefusion_host', '/c/codefusion_host'),
        isTrue,
      );
      expect(
        cmds.isProgram('/a/b/Codefusion_host', '/c/codefusion_host'),
        isFalse,
      );
    });
  });

  group('backgroundCommand', () {
    test('macOS appends the output to the log and execs the program', () {
      final (exe, args) = _mac(_Runner())
          .backgroundCommand('/h/host', ['--x'], '/d/host.log');
      expect(exe, '/bin/sh');
      expect(args.skip(2), ['sh', '/d/host.log', '/h/host', '--x']);
      expect(args[1], contains('exec "\$@"'));
    });

    test('Windows starts the program itself', () {
      final (exe, args) = _windows(_Runner())
          .backgroundCommand(r'C:\h\host.exe', ['--x'], r'C:\d\host.log');
      expect(exe, r'C:\h\host.exe');
      expect(args, ['--x']);
    });
  });

  group('applications', () {
    test('macOS picks .app bundles from /Applications', () {
      final cmds = _mac(_Runner());
      expect(cmds.applicationsFolder, '/Applications');
      expect(cmds.applicationExtensions, ['app']);
      _expectCommand(
        cmds.openWithCommand('/Applications/Zed.app', '/p/a.dart'),
        '/usr/bin/open',
        ['-a', '/Applications/Zed.app', '/p/a.dart'],
      );
    });

    test('Windows picks programs from Program Files', () {
      final cmds = PlatformCommands.forPlatform(
        env: PlatformEnv(
          environment: {'ProgramFiles': r'D:\Programs'},
          isWindows: true,
        ),
      );
      expect(cmds.applicationsFolder, r'D:\Programs');
      expect(cmds.applicationExtensions, contains('exe'));
      _expectCommand(
        cmds.openWithCommand(r'D:\Zed\zed.exe', r'C:\p\a.dart'),
        r'D:\Zed\zed.exe',
        [r'C:\p\a.dart'],
      );
    });
  });

  group('defaultShell', () {
    test('macOS uses SHELL, then zsh', () {
      PlatformCommands shell(Map<String, String> e) =>
          PlatformCommands.forPlatform(
            env: PlatformEnv(environment: e, isWindows: false),
            isMacOS: true,
          );
      expect(shell({'SHELL': '/bin/fish'}).defaultShell, '/bin/fish');
      expect(shell({}).defaultShell, '/bin/zsh');
    });
  });

  group('registryPath', () {
    const machine =
        '\r\nHKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Control\\'
        'Session Manager\\Environment\r\n'
        '    Path    REG_EXPAND_SZ    %SystemRoot%\\system32;'
        'C:\\Program Files (x86)\\cloudflared\\\r\n\r\n';
    const user =
        '\r\nHKEY_CURRENT_USER\\Environment\r\n'
        '    Path    REG_EXPAND_SZ    %USERPROFILE%\\.local\\bin;%NOPE%\\x\r\n\r\n';

    test('parses the value from reg query output', () {
      expect(
        WindowsCommands.parseRegQuery(machine, 'Path'),
        r'%SystemRoot%\system32;C:\Program Files (x86)\cloudflared\',
      );
      expect(WindowsCommands.parseRegQuery('ERROR: not found', 'Path'), isNull);
    });

    test('joins the system and user Path, expanding variables', () async {
      final calls = <List<String>>[];
      final commands = WindowsCommands(
        env: PlatformEnv(
          environment: {
            'SystemRoot': r'C:\Windows',
            'UserProfile': r'C:\Users\me',
          },
          isWindows: true,
        ),
        run: (exe, args) async {
          calls.add(args);
          return ProcessResult(
            1,
            0,
            args[1].startsWith('HKLM') ? machine : user,
            '',
          );
        },
      );
      expect(
        await commands.registryPath(),
        r'C:\Windows\system32;C:\Program Files (x86)\cloudflared\;'
        r'C:\Users\me\.local\bin;%NOPE%\x',
      );
      expect(calls.map((a) => a[1]).toList(), [
        startsWith('HKLM'),
        r'HKCU\Environment',
      ]);
    });

    test('is null when neither key can be read', () async {
      final commands = WindowsCommands(
        env: PlatformEnv(environment: const {}, isWindows: true),
        run: (exe, args) async => ProcessResult(1, 1, '', 'ERROR'),
      );
      expect(await commands.registryPath(), isNull);
    });
  });
}
