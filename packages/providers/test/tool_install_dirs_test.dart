import 'dart:io';

import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// Tools installed while the Host runs, into folders its `PATH` lacks (the
/// Setup screen's installers), are still found for the next turn.
void main() {
  late Directory home;
  late Map<String, String> env;

  setUp(() {
    home = Directory.systemTemp.createTempSync('cf_tools_home_');
    final empty = Directory('${home.path}/empty')..createSync();
    env = {
      'HOME': home.path,
      'USERPROFILE': home.path,
      'LOCALAPPDATA': '${home.path}/local',
      'APPDATA': '${home.path}/roaming',
      'PATH': empty.path,
      'PATHEXT': '.EXE;.CMD',
    };
  });

  tearDown(() => home.deleteSync(recursive: true));

  /// Puts an executable [name] in [dir] (`name.exe` on Windows).
  String install(String dir, String name) {
    Directory(dir).createSync(recursive: true);
    final file = File(Platform.isWindows ? '$dir/$name.exe' : '$dir/$name')
      ..writeAsStringSync('');
    if (!Platform.isWindows) Process.runSync('chmod', ['+x', file.path]);
    return file.path;
  }

  test('Claude Code installed after the adapter was made is found', () async {
    final adapter = ClaudeCodeAdapter(environment: env);
    expect(await adapter.isAvailable(), isFalse);

    final path = install('${home.path}/.local/bin', 'claude');
    expect(await adapter.isAvailable(), isTrue);
    expect(
      File(adapter.executablePath).resolveSymbolicLinksSync(),
      File(path).resolveSymbolicLinksSync(),
    );
  });

  test("Codex in its installer's folder, not on PATH, is found", () async {
    final adapter = CodexAdapter(environment: env);
    // Homebrew's folders are searched whatever HOME is, so a Mac with Codex
    // from Homebrew already finds it: nothing left to show here.
    if (await adapter.isAvailable()) {
      markTestSkipped('Codex is installed in a system folder on this machine');
      return;
    }
    install(
      Platform.isWindows
          ? '${home.path}/local/Programs/OpenAI/Codex/bin'
          : '${home.path}/.npm-global/bin',
      'codex',
    );
    expect(await adapter.isAvailable(), isTrue);
  });

  test('a path given explicitly is used as is', () {
    expect(
      ClaudeCodeAdapter(
        executablePath: '/opt/claude',
        environment: env,
      ).executablePath,
      '/opt/claude',
    );
  });
}
