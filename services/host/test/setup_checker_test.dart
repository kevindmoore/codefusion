import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/setup/host_setup_handler.dart';
import 'package:codefusion_host/src/setup/setup_checker.dart';
import 'package:codefusion_host/src/setup/tool_locator.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

/// A locator over a pretend file system: [files] are the executables.
ToolLocator _locator(
  Set<String> files, {
  String path = '/usr/bin:/bin',
  String? loginPath,
}) => ToolLocator(
  environment: {'HOME': '/Users/me', 'PATH': path},
  loginShellPath: () async => loginPath,
  isExecutable: files.contains,
  isWindows: false,
);

void main() {
  group('ToolLocator', () {
    test(
      'finds a tool the Host PATH misses via the login shell PATH',
      () async {
        final locator = _locator({
          '/opt/homebrew/bin/codex',
        }, loginPath: '/opt/homebrew/bin:/usr/bin');
        expect(await locator.find('codex'), '/opt/homebrew/bin/codex');
      },
    );

    test('falls back to common install folders under HOME', () async {
      final locator = _locator({'/Users/me/.local/bin/claude'});
      expect(await locator.find('claude'), '/Users/me/.local/bin/claude');
      expect(await locator.find('nope'), isNull);
    });

    test('searches the Host PATH first and lists folders once', () async {
      final locator = _locator(
        {'/custom/bin/git', '/usr/bin/git'},
        path: '/custom/bin:/usr/bin',
        loginPath: '/usr/bin:/custom/bin',
      );
      expect(await locator.find('git'), '/custom/bin/git');
      final dirs = await locator.searchDirs();
      expect(dirs.where((d) => d == '/usr/bin'), hasLength(1));
    });

    test('on Windows finds npm .cmd shims and ignores Git Bash HOME', () async {
      final locator = ToolLocator(
        environment: {
          'HOME': '/c/Users/me',
          'USERPROFILE': r'C:\Users\me',
          'APPDATA': r'C:\Users\me\AppData\Roaming',
          'PATH': r'C:\Windows\system32;C:\Program Files\Git\cmd',
          'PATHEXT': '.COM;.EXE;.BAT;.CMD',
        },
        isExecutable: {
          r'C:\Users\me\AppData\Roaming\npm\claude.cmd',
          r'C:\Program Files\Git\cmd\git.exe',
          r'C:\Users\me\.local\bin\agy.exe',
        }.contains,
        isWindows: true,
      );
      expect(
        await locator.find('claude'),
        r'C:\Users\me\AppData\Roaming\npm\claude.cmd',
      );
      expect(await locator.find('git'), r'C:\Program Files\Git\cmd\git.exe');
      expect(await locator.find('agy'), r'C:\Users\me\.local\bin\agy.exe');
      final dirs = await locator.searchDirs();
      expect(dirs.where((d) => d == r'C:\Program Files\Git\cmd'), hasLength(1));
      expect(dirs.any((d) => d.startsWith('/c/')), isFalse);
    });

    test('finds git on this machine', () async {
      expect(await ToolLocator().find('git'), isNotNull);
    });
  });

  group('SetupChecker', () {
    SetupChecker checker({
      Set<String> files = const {},
      Map<String, ({int exitCode, String stdout, String stderr})> answers =
          const {},
      Map<String, List<String>> servers = const {},
      String? routerUrl,
    }) => SetupChecker(
      locator: _locator(files),
      run: (exe, args, timeout) async {
        final answer = answers[exe];
        if (answer == null) throw TimeoutException('slow', timeout);
        return answer;
      },
      fetchModels: (url) async => servers[url],
      routerBaseUrl: () async => routerUrl,
    );

    test('reports version, location and missing tools', () async {
      final items = await checker(
        files: {'/usr/bin/git', '/Users/me/.local/bin/claude'},
        answers: {
          '/usr/bin/git': (
            exitCode: 0,
            stdout: 'git version 2.54.0\n',
            stderr: '',
          ),
          '/Users/me/.local/bin/claude': (
            exitCode: 0,
            stdout: '\n2.1.335 (Claude Code)\n',
            stderr: '',
          ),
        },
      ).checkAll();
      final byId = {for (final i in items) i.id: i};

      expect(
        byId.keys,
        containsAll([
          'claude',
          'codex',
          'antigravity',
          'opencode',
          'git',
          'flutter',
          'modelServer',
        ]),
      );
      expect(byId['claude']!.state, SetupItemState.ready);
      expect(byId['claude']!.version, '2.1.335 (Claude Code)');
      expect(byId['claude']!.location, '/Users/me/.local/bin/claude');
      expect(byId['claude']!.provider, 'claudeCode');
      expect(byId['git']!.kind, SetupItemKind.tool);
      expect(byId['codex']!.state, SetupItemState.missing);
      expect(byId['codex']!.docsUrl, startsWith('https://'));
      expect(byId['modelServer']!.state, SetupItemState.missing);
    });

    test('a tool that fails or hangs is broken, with the reason', () async {
      final c = checker(
        files: {'/usr/bin/codex', '/usr/bin/agy'},
        answers: {
          '/usr/bin/codex': (
            exitCode: 1,
            stdout: '',
            stderr: 'dyld: missing library',
          ),
        },
      );
      final failed = await c.checkTool(SetupChecker.tools[1]);
      expect(failed.state, SetupItemState.broken);
      expect(failed.detail, contains('dyld: missing library'));

      final hung = await c.checkTool(SetupChecker.tools[2]);
      expect(hung.state, SetupItemState.broken);
      expect(hung.detail, contains('did not answer'));
    });

    test('uses the router server first, then the usual local ports', () async {
      final routed = await checker(
        routerUrl: 'http://192.168.1.5:1234/v1',
        servers: {
          'http://192.168.1.5:1234/v1': ['a', 'b', 'c', 'd', 'e'],
          'http://127.0.0.1:1234/v1': ['x'],
        },
      ).checkModelServer();
      expect(routed.state, SetupItemState.ready);
      expect(routed.location, 'http://192.168.1.5:1234/v1');
      expect(routed.detail, '5 models: a, b, c and 2 more');

      final ollama = await checker(
        servers: {
          'http://127.0.0.1:11434/v1': ['gemma'],
        },
      ).checkModelServer();
      expect(ollama.version, 'Ollama');
      expect(ollama.detail, '1 model: gemma');
    });
  });

  group('HostSetupHandler', () {
    test('remembers that setup was finished', () async {
      final dir = Directory.systemTemp.createTempSync('cf_setup_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/setup.json');
      HostSetupHandler handler() => HostSetupHandler(
        checker: SetupChecker(
          locator: _locator(const {}),
          fetchModels: (_) async => null,
        ),
        stateFile: file,
      );

      final before = await handler().handle(HostMethods.setupStatus, const {});
      expect(before['completedAt'], isNull);
      expect(before['items'] as List, hasLength(SetupChecker.tools.length + 1));

      await handler().handle(HostMethods.setupComplete, const {});
      final after = await handler().handle(HostMethods.setupStatus, const {});
      expect(after['completedAt'], isA<String>());
      expect(jsonDecode(file.readAsStringSync()), contains('completedAt'));
    });
  });
}
