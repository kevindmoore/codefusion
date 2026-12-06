import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// Runs the real `agy acp` (Antigravity) through [AcpProviderAdapter], one
/// short turn per test. Opt in with `CODEFUSION_LIVE_AGY=1`.
void main() {
  final enabled = Platform.environment['CODEFUSION_LIVE_AGY'] == '1';
  final home = Platform.environment['HOME'] ?? '';
  // CODEFUSION_AGY_BIN points at a wrapper (for example one that tees the
  // raw ACP traffic) instead of the installed `agy`.
  final agy =
      Platform.environment['CODEFUSION_AGY_BIN'] ??
      (File('$home/.local/bin/agy').existsSync()
          ? '$home/.local/bin/agy'
          : 'agy');

  Future<
    ({List<(String, String)> asked, List<AgentEvent> events, Directory dir})
  >
  run(String prompt, {required bool approve}) async {
    final dir = await Directory.systemTemp.createTemp('cf-agy-');
    addTearDown(() => dir.delete(recursive: true));
    final asked = <(String, String)>[];
    final events =
        await AcpProviderAdapter(
              kind: ProviderKind.antigravity,
              displayName: 'Antigravity',
              executablePath: agy,
            )
            .runTurn(
              ProviderTurnRequest(
                conversationId: 'live',
                workingDirectory: dir.path,
                prompt: prompt,
                onPermissionRequest: (_, toolName, desc) async {
                  asked.add((toolName, desc));
                  return approve;
                },
              ),
            )
            .toList();
    for (final e in events) {
      stdout.writeln(
        '  ${e.kind.name} ${e.toolName ?? ''} '
        '${(e.text ?? e.errorMessage ?? e.toolInput ?? '').replaceAll('\n', ' ')}',
      );
    }
    for (final a in asked) {
      stdout.writeln('  ASKED ${a.$1} ${a.$2}');
    }
    return (asked: asked, events: events, dir: dir);
  }

  test(
    'a plain reply completes',
    () async {
      final r = await run('Reply with the single word: ok', approve: false);
      expect(r.events.where((e) => e.kind == AgentEventKind.failed), isEmpty);
      expect(
        r.events.where((e) => e.kind == AgentEventKind.textDelta),
        isNotEmpty,
      );
    },
    skip: enabled ? false : 'set CODEFUSION_LIVE_AGY=1',
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'a shell command asks CodeFusion, and approving runs it',
    () async {
      final r = await run(
        'Use your shell tool to run exactly this command once, then stop: '
        'touch cf_probe_marker.txt',
        approve: true,
      );
      expect(r.events.where((e) => e.kind == AgentEventKind.failed), isEmpty);
      expect(r.asked, isNotEmpty, reason: 'expected a permission request');
      expect(r.asked.first.$1, 'Bash');
      expect(r.asked.first.$2, contains('touch cf_probe_marker.txt'));
      expect(File('${r.dir.path}/cf_probe_marker.txt').existsSync(), isTrue);
    },
    skip: enabled ? false : 'set CODEFUSION_LIVE_AGY=1',
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'a file write inside the project runs without asking, like Claude',
    () async {
      final r = await run(
        'Use your file-writing tool (not the shell) to create the file '
        'notes/hello.txt containing the word hi. Do nothing else.',
        approve: false,
      );
      expect(r.asked, isEmpty);
      expect(File('${r.dir.path}/notes/hello.txt').existsSync(), isTrue);
      // The chat and Review Changes see it as an Edit of that file.
      final call = r.events.firstWhere(
        (e) => e.kind == AgentEventKind.toolCall,
      );
      expect(call.toolName, 'Edit');
      expect(call.toolInput, contains('notes/hello.txt'));
    },
    skip: enabled ? false : 'set CODEFUSION_LIVE_AGY=1',
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'a file write outside the project asks as an Edit of that path',
    () async {
      final outside = await Directory.systemTemp.createTemp('cf-agy-out-');
      addTearDown(() => outside.delete(recursive: true));
      final r = await run(
        'Use your file-writing tool (not the shell) to create the file '
        '${outside.path}/hello.txt containing the word hi. Do nothing else.',
        approve: true,
      );
      final edits = r.asked.where((a) => a.$1 == 'Edit').toList();
      expect(edits, isNotEmpty, reason: 'asked: ${r.asked}');
      expect(edits.first.$2, contains('hello.txt'));
    },
    skip: enabled ? false : 'set CODEFUSION_LIVE_AGY=1',
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'denying a shell command stops it from running',
    () async {
      final r = await run(
        'Use your shell tool to run exactly this command once, then stop: '
        'touch cf_probe_marker.txt',
        approve: false,
      );
      expect(r.asked, isNotEmpty, reason: 'expected a permission request');
      expect(File('${r.dir.path}/cf_probe_marker.txt').existsSync(), isFalse);
      // The chat shows why the turn stopped instead of ending silently.
      final error = r.events.firstWhere(
        (e) => e.kind == AgentEventKind.toolError,
      );
      expect(error.toolName, 'Bash');
      expect(error.errorMessage, startsWith('Permission denied in CodeFusion'));
    },
    skip: enabled ? false : 'set CODEFUSION_LIVE_AGY=1',
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
