import 'dart:io';

import 'package:codefusion_host/src/setup/host_setup_handler.dart';
import 'package:codefusion_host/src/setup/install_recipes.dart';
import 'package:codefusion_host/src/setup/setup_checker.dart';
import 'package:codefusion_host/src/setup/setup_installer.dart';
import 'package:codefusion_host/src/setup/tool_locator.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

import 'support/fake_tool.dart';

/// A pretend installer: prints coloured output and its arguments, then
/// exits with the code in its first argument, or waits when it is `hang`.
const _installerScript = r'''
import 'dart:io';

Future<void> main(List<String> args) async {
  stdout.writeln('\x1B[32mDownloading\x1B[0m ${args.join(' ')}');
  stderr.writeln('a warning');
  if (args.first == 'hang') await Future<void>.delayed(Duration(minutes: 5));
  exit(int.parse(args.first));
}
''';

InstallRecipe _recipe(String runner, List<String> args) => (
  runner: runner,
  args: args,
  command: '$runner ${args.join(' ')}',
  signIn: 'tool login',
);

void main() {
  group('InstallRecipes', () {
    List<String> commands(
      String id, {
      bool windows = false,
      bool mac = false,
    }) => [
      for (final r in InstallRecipes.forTool(
        id,
        isWindows: windows,
        isMacOS: mac,
      ))
        '${r.runner}: ${r.command}',
    ];

    test("uses each vendor's own installer", () {
      expect(commands('claude', windows: true), [
        'powershell: irm https://claude.ai/install.ps1 | iex',
      ]);
      expect(commands('claude', mac: true), [
        'bash: curl -fsSL https://claude.ai/install.sh | bash',
      ]);
      expect(commands('codex', windows: true), [
        'powershell: irm https://chatgpt.com/codex/install.ps1 | iex',
        'npm: npm install -g @openai/codex',
      ]);
      expect(commands('codex', mac: true), [
        'brew: brew install --cask codex',
        'npm: npm install -g @openai/codex',
      ]);
      expect(commands('opencode', windows: true), [
        'npm: npm install -g opencode-ai',
        startsWith('powershell: if (-not (Get-Command npm'),
      ]);
      expect(commands('opencode'), [
        'bash: curl -fsSL https://opencode.ai/install | bash',
        'npm: npm install -g opencode-ai',
      ]);
    });

    test('installs the rest with winget on Windows', () {
      expect(commands('antigravity', windows: true), [
        'winget: winget install --id Google.AntigravityCLI',
      ]);
      expect(commands('git', windows: true), [
        'winget: winget install --id Git.Git',
      ]);
      expect(commands('cloudflared', windows: true), [
        'winget: winget install --id Cloudflare.cloudflared',
      ]);
      expect(commands('cloudflared', mac: true), [
        'brew: brew install cloudflared',
      ]);
      final git = InstallRecipes.forTool(
        'git',
        isWindows: true,
        isMacOS: false,
      ).single;
      expect(
        git.args,
        containsAll([
          '--exact',
          '--accept-package-agreements',
          '--accept-source-agreements',
          '--disable-interactivity',
        ]),
      );
    });

    test('without npm, OpenCode on Windows installs Node.js first', () {
      final script = InstallRecipes.forTool(
        'opencode',
        isWindows: true,
        isMacOS: false,
      ).last.args.last;
      expect(script, contains('winget install --id OpenJS.NodeJS.LTS'));
      expect(script, contains("GetEnvironmentVariable('Path', 'Machine')"));
      expect(
        script,
        contains(r'npm install -g opencode-ai; exit $LASTEXITCODE'),
      );
    });

    test('keeps a link only for the rest', () {
      expect(commands('flutter', windows: true), isEmpty);
      expect(commands('flutter', mac: true), isEmpty);
      for (final id in ['antigravity', 'git']) {
        expect(commands(id, mac: true), isEmpty, reason: id);
      }
    });

    test('the PowerShell recipe never waits on a prompt', () {
      final r = InstallRecipes.forTool(
        'claude',
        isWindows: true,
        isMacOS: false,
      );
      expect(r.single.args, containsAll(['-NonInteractive', '-NoProfile']));
    });
  });

  group('SetupInstaller', () {
    late Directory dir;
    late ToolLocator locator;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('cf_install_');
      final script = File('${dir.path}/installer.dart')
        ..writeAsStringSync(_installerScript);
      FakeTool.dart(dir, 'fakeinst', script.path);
      locator = ToolLocator(
        environment: {
          'PATH': dir.path,
          'PATHEXT': '.EXE;.CMD;.BAT',
          'HOME': dir.path,
          'USERPROFILE': dir.path,
        },
        loginShellPath: () async => null,
      );
    });

    tearDown(() => dir.deleteSync(recursive: true));

    SetupInstaller installer(List<InstallRecipe> recipes) =>
        SetupInstaller(locator: locator, recipesFor: (_) => recipes);

    test('plans with the first runner this computer has', () async {
      final planned = await installer([
        _recipe('not-here', const []),
        _recipe('fakeinst', const ['0']),
      ]).plan('claude');
      expect(planned?.recipe.runner, 'fakeinst');
      expect(
        await installer([_recipe('not-here', const [])]).plan('x'),
        isNull,
      );
    });

    test('streams output without escape codes and reports the exit', () async {
      final output = StringBuffer();
      final r = await installer([
        _recipe('fakeinst', const ['3', 'two words']),
      ]).install('claude', output.write);
      expect(r.exitCode, 3);
      expect(r.cancelled, isFalse);
      expect(output.toString(), contains('Downloading 3 two words'));
      expect(output.toString(), contains('a warning'));
      expect(output.toString(), isNot(contains('\x1B')));
    });

    test('runs one install per tool, and Stop ends it', () async {
      final i = installer([
        _recipe('fakeinst', const ['hang']),
      ]);
      final output = StringBuffer();
      final running = i.install('codex', output.write);
      while (!output.toString().contains('Downloading')) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(i.isRunning('codex'), isTrue);
      await expectLater(i.install('codex', (_) {}), throwsStateError);
      expect(i.cancel('codex'), isTrue);
      final r = await running.timeout(const Duration(seconds: 20));
      expect(r.cancelled, isTrue);
      expect(i.isRunning('codex'), isFalse);
      expect(i.cancel('codex'), isFalse);
    });

    test('refuses a tool nothing here can install', () async {
      await expectLater(
        installer(const []).install('git', (_) {}),
        throwsStateError,
      );
    });

    group('HostSetupHandler', () {
      HostSetupHandler handler(List<(String, Map<String, Object?>)> events) =>
          HostSetupHandler(
            checker: SetupChecker(
              locator: locator,
              run: (exe, args, timeout) async =>
                  (exitCode: 0, stdout: '1.0.0', stderr: ''),
              fetchModels: (_) async => null,
            ),
            stateFile: null,
            installer: installer([
              _recipe('fakeinst', const ['0']),
            ]),
            emitEvent: (m, p) => events.add((m, p)),
          );

      test('status offers the install command for missing tools', () async {
        final res = await handler([]).handle(HostMethods.setupStatus, {});
        final items = [
          for (final j in (res['items'] as List).cast<Map<String, Object?>>())
            SetupItem.fromJson(j),
        ];
        final claude = items.firstWhere((i) => i.id == 'claude');
        expect(claude.state, SetupItemState.missing);
        expect(claude.installCommand, 'fakeinst 0');
        final server = items.firstWhere((i) => i.id == 'modelServer');
        expect(server.installCommand, isNull);
      });

      test('install streams output events and checks again', () async {
        final events = <(String, Map<String, Object?>)>[];
        final res = await handler(events)
            .handle(HostMethods.setupInstall, {'id': 'claude'});
        expect(res['exitCode'], 0);
        expect(res['signIn'], 'tool login');
        expect(
          SetupItem.fromJson(res['item']! as Map<String, Object?>).id,
          'claude',
        );
        expect(events.map((e) => e.$1).toSet(), {
          HostMethods.eventSetupInstallOutput,
        });
        expect(
          events.map((e) => e.$2['text']).join(),
          contains('Downloading 0'),
        );
      });

      test('install refuses an unknown id', () async {
        await expectLater(
          handler([]).handle(HostMethods.setupInstall, {'id': 'rm -rf'}),
          throwsArgumentError,
        );
      });
    });
  });
}
