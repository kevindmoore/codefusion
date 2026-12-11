import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/usage/claude_limits_store.dart';
import 'package:codefusion_host/src/usage/provider_usage_parsers.dart';
import 'package:core/core.dart';
import 'package:core/io.dart';
import 'package:providers/providers.dart';

/// Reads every provider's account limits for the usage pop-up:
/// Codex live from `codex app-server`, Antigravity live from
/// `agy usage --json`, Claude from the last reply (see [ClaudeLimitsStore]).
class ProviderUsageService {
  ProviderUsageService({
    ClaudeLimitsStore? claudeLimits,
    this.codexPath = 'codex',
    String? agyPath,
    this.timeout = const Duration(seconds: 20),
  }) : claudeLimits = claudeLimits ?? ClaudeLimitsStore(),
       agyPath = agyPath ?? _defaultAgy();

  final ClaudeLimitsStore claudeLimits;
  final String codexPath;
  final String agyPath;
  final Duration timeout;

  static String _defaultAgy() {
    final env = PlatformEnv.current;
    return env.findExecutable(env.inHome(['.local', 'bin', 'agy'])) ?? 'agy';
  }

  /// All three at once; one failing never hides the others.
  Future<List<ProviderUsageReport>> readAll() => Future.wait([
    claude(),
    _guard(ProviderKind.codex, 'Codex', codex),
    _guard(ProviderKind.antigravity, 'Antigravity', antigravity),
  ]);

  Future<ProviderUsageReport> claude() async {
    final last = await claudeLimits.read();
    return ProviderUsageParsers.claude(last.snapshot, last.savedAt);
  }

  Future<ProviderUsageReport> codex() async {
    final process = await Process.start(
      codexPath,
      ['app-server'],
      environment: ProviderEnvironment.forChild(),
      includeParentEnvironment: false,
      runInShell: false,
    );
    // A write after codex exited fails on stdin's done future; unheard,
    // that "broken pipe" error escapes and can crash the Host.
    unawaited(process.stdin.done.catchError((Object _) {}));
    try {
      final result = Completer<Map<String, Object?>>();
      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            try {
              final msg = jsonDecode(line);
              if (msg is Map && msg['id'] == 2 && !result.isCompleted) {
                if (msg['error'] != null) {
                  result.completeError(StateError('${msg['error']}'));
                } else {
                  result.complete(
                    (msg['result'] as Map? ?? const {}).cast<String, Object?>(),
                  );
                }
              }
            } catch (_) {}
          });
      process.stderr.drain<void>();
      for (final msg in [
        {
          'id': 1,
          'method': 'initialize',
          'params': {
            'clientInfo': {'name': 'codefusion', 'version': '0.1.0'},
          },
        },
        {'method': 'initialized'},
        {'id': 2, 'method': 'account/rateLimits/read'},
      ]) {
        process.stdin.writeln(jsonEncode({'jsonrpc': '2.0', ...msg}));
      }
      return ProviderUsageParsers.codex(await result.future.timeout(timeout));
    } finally {
      ProcessStopper.stop(process);
    }
  }

  Future<ProviderUsageReport> antigravity() async {
    // `Process.run(...).timeout` would leave `agy` running after a timeout;
    // this kills it.
    final process = await Process.start(
      agyPath,
      ['usage', '--json'],
      environment: ProviderEnvironment.forChild(),
      includeParentEnvironment: false,
      runInShell: false,
    );
    final stdoutText = process.stdout.transform(utf8.decoder).join();
    final stderrText = process.stderr.transform(utf8.decoder).join();
    final int exitCode;
    try {
      exitCode = await process.exitCode.timeout(timeout);
    } on TimeoutException {
      ProcessStopper.stop(process, force: true);
      rethrow;
    }
    final err = (await stderrText).trim();
    if (exitCode != 0) {
      throw StateError(
        err.isEmpty
            ? 'agy usage exited with code $exitCode'
            : err.split('\n').first,
      );
    }
    final json = jsonDecode(await stdoutText);
    return ProviderUsageParsers.antigravity(
      (json as Map).cast<String, Object?>(),
    );
  }

  /// A report saying why [read] failed, instead of failing the whole call.
  static Future<ProviderUsageReport> _guard(
    ProviderKind kind,
    String label,
    Future<ProviderUsageReport> Function() read,
  ) async {
    try {
      return await read();
    } on ProcessException {
      return ProviderUsageReport(
        provider: kind,
        label: label,
        error: '$label is not installed on this computer.',
      );
    } on TimeoutException {
      return ProviderUsageReport(
        provider: kind,
        label: label,
        error: '$label did not answer in time.',
      );
    } catch (e) {
      return ProviderUsageReport(
        provider: kind,
        label: label,
        error: 'Could not read $label usage: $e',
      );
    }
  }
}
