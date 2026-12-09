import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/routing/router_prompt.dart';
import 'package:codefusion_host/src/routing/router_unavailable.dart';
import 'package:core/core.dart';
import 'package:providers/providers.dart';

/// Starts a process the way [Process.start] does; tests pass a fake.
typedef RouterProcessStarter = Future<Process> Function(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
  Map<String, String>? environment,
  bool includeParentEnvironment,
  bool runInShell,
});

/// Classifies a request with Claude (Haiku by default) through the user's
/// signed-in `claude` CLI, so routing runs on their Claude plan. It never
/// uses an API key: paid-billing variables are removed from the child's
/// environment, the same as for Claude turns.
///
/// Tools, settings, MCP servers, slash commands and session files are all
/// off, and it runs in the system temp folder, so a decision can't read or
/// change the project. Same prompt and schema as the local router
/// ([RouterPrompt]); measured in `research/router_spike` (round 4).
///
/// `--bare` is deliberately not used: it skips the keychain, so the CLI
/// would not be signed in.
class ClaudeCliClassifier {
  ClaudeCliClassifier({
    String? executablePath,
    RouterProcessStarter? startProcess,
    this._environment,
    this._workingDirectory,
    this.timeout = defaultTimeout,
    DateTime Function()? clock,
  }) : executablePath = executablePath ?? ClaudeCodeAdapter().executablePath,
       _start = startProcess ?? Process.start,
       _clock = clock ?? DateTime.now;

  /// A decision usually takes ~3 s (mostly CLI start-up); p95 was 5.6 s.
  static const defaultTimeout = Duration(seconds: 15);

  /// Most request characters sent for one decision. The kind and size of
  /// the work show in its start; a pasted log or file only costs tokens
  /// and can exceed the OS argument limit.
  static const maxRequestChars = 4096;

  /// How long a "not signed in" answer keeps Auto off when no decision
  /// succeeds in between; after it the next decision checks again.
  static const signedOutMemory = Duration(minutes: 10);

  static const notSignedIn = 'Claude CLI is not signed in';
  static const tooLong = 'Request too long for the Claude router';

  final DateTime Function() _clock;
  DateTime? _signedOutAt;

  /// Whether the CLI recently said it is not signed in (cleared by the next
  /// decision that succeeds, or after [signedOutMemory]).
  bool get signedOut {
    final at = _signedOutAt;
    return at != null && _clock().difference(at) < signedOutMemory;
  }

  /// [prompt] cut to [maxRequestChars], with a note saying it was cut.
  static String routingText(String prompt) {
    if (prompt.length <= maxRequestChars) return prompt;
    var end = maxRequestChars;
    // Don't split a surrogate pair.
    final last = prompt.codeUnitAt(end - 1);
    if (last >= 0xD800 && last <= 0xDBFF) end--;
    return '${prompt.substring(0, end)}\n'
        '[Request truncated for routing: ${prompt.length - end} more '
        'characters not shown]';
  }

  /// Same lookup as [ClaudeCodeAdapter], so routing uses the Claude that
  /// runs turns.
  final String executablePath;
  final Duration timeout;
  final RouterProcessStarter _start;

  /// Base environment before paid API keys are removed; the Host's own by
  /// default.
  final Map<String, String>? _environment;
  final String? _workingDirectory;

  /// The CLI arguments for one decision. The user text always starts with
  /// `Project:`, `Earlier request:` or `Request:`, never with `-`, so the
  /// CLI can't read it as an option.
  static List<String> buildArgs(String model, String userText) => [
    '-p',
    '--model', model, //
    '--tools', '',
    '--setting-sources', '',
    '--strict-mcp-config',
    '--disable-slash-commands',
    '--no-session-persistence',
    '--effort', 'low',
    '--system-prompt', RouterPrompt.systemPrompt,
    '--output-format', 'json',
    '--json-schema', jsonEncode(RouterPrompt.schema),
    userText,
  ];

  /// Classifies [prompt]. Throws [RouterUnavailable] with a user-facing
  /// message when the CLI is missing, signed out, slow, or answers badly.
  Future<Classification> classify(
    RouterEndpointConfig config, {
    required String prompt,
    int? trackedFiles,
    String? earlierRequest,
  }) async {
    final model = config.claudeModel.trim().isEmpty
        ? RouterEndpointConfig.defaultClaudeModel
        : config.claudeModel.trim();
    final Process process;
    try {
      process = await _start(
        executablePath,
        buildArgs(
          model,
          RouterPrompt.userMessage(
            routingText(prompt),
            trackedFiles: trackedFiles,
            earlierRequest: earlierRequest,
          ),
        ),
        workingDirectory: _workingDirectory ?? Directory.systemTemp.path,
        environment: ProviderEnvironment.forChild(_environment),
        includeParentEnvironment: false,
        runInShell: false,
      );
    } on ProcessException catch (e) {
      // E2BIG (7): the arguments exceed the OS limit; the CLI is there.
      if (e.errorCode == 7 ||
          e.message.toLowerCase().contains('argument list too long')) {
        throw RouterUnavailable(tooLong);
      }
      throw RouterUnavailable('Claude CLI not found');
    }
    unawaited(process.stdin.close().catchError((Object _) {}));
    const decoder = Utf8Decoder(allowMalformed: true);
    final List<Object> results;
    try {
      // One deadline for the exit and both pipes: a child the CLI left
      // running can hold stdout open after the CLI exits.
      results = await Future.wait<Object>([
        process.exitCode,
        process.stdout.transform(decoder).join(),
        process.stderr.transform(decoder).join(),
      ]).timeout(timeout);
    } on TimeoutException {
      process.kill(ProcessSignal.sigkill);
      throw RouterUnavailable('Claude router timed out');
    }
    try {
      final c = parse(
        results[1] as String,
        exitCode: results[0] as int,
        stderr: results[2] as String,
      );
      _signedOutAt = null;
      return c;
    } on RouterUnavailable catch (e) {
      if (e.message == notSignedIn) _signedOutAt = _clock();
      rethrow;
    }
  }

  /// Reads the CLI's `--output-format json` result. Never trusts it.
  static Classification parse(
    String stdout, {
    int exitCode = 0,
    String stderr = '',
  }) {
    Object? decoded;
    try {
      decoded = jsonDecode(stdout.trim());
    } catch (_) {
      decoded = null;
    }
    final result = decoded is Map ? decoded : null;
    if (exitCode != 0 || result == null || result['is_error'] == true) {
      final text = '${result?['result'] ?? ''} $stderr'.toLowerCase();
      if (text.contains('login') ||
          text.contains('log in') ||
          text.contains('not logged') ||
          text.contains('authenticat')) {
        throw RouterUnavailable(notSignedIn);
      }
      if (result == null && exitCode == 0) {
        throw RouterUnavailable('Claude router returned invalid JSON');
      }
      throw RouterUnavailable('Claude router failed (exit $exitCode)');
    }
    final answer = result['structured_output'];
    if (answer is Map) return RouterPrompt.fromAnswer(answer);
    // Older CLIs may put the JSON in the text result instead.
    final text = result['result'];
    final match = text is String
        ? RegExp(r'\{[\s\S]*\}').firstMatch(text)
        : null;
    if (match == null) {
      throw RouterUnavailable('Claude router returned no JSON');
    }
    try {
      return RouterPrompt.fromAnswer(jsonDecode(match.group(0)!) as Map);
    } on RouterUnavailable {
      rethrow;
    } catch (_) {
      throw RouterUnavailable('Claude router returned invalid JSON');
    }
  }
}
