import 'dart:async';
import 'dart:convert';

/// One line for the runner log.
typedef RunnerLine = ({String text, bool isError});

/// The result of a hot reload or hot restart.
typedef FlutterActionResult = ({bool ok, String message});

/// Reads `flutter run --machine` output and drives the running app through
/// the tool's JSON-RPC stdin, the way IDEs do. Without it the log shows raw
/// JSON, and a hot reload gives no sign of whether it worked.
class FlutterMachineSession {
  FlutterMachineSession(this._send);

  /// Writes one line to the Flutter tool's stdin.
  final void Function(String line) _send;

  final _pending = <int, Completer<Map<String, Object?>>>{};
  int _nextId = 1;

  /// Set once the tool reports `app.start`; needed for every app request.
  String? appId;

  /// The Dart VM service address, once the app reports it.
  String? vmServiceUri;

  /// The page a web app is served on, once the tool reports it.
  String? webUrl;

  bool get isStarted => appId != null;

  /// Turns one stdout line into lines for the log. Text that isn't a machine
  /// message (build output, plain prints) is kept as it is.
  List<RunnerLine> handleLine(String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('[{') || !trimmed.endsWith('}]')) {
      return [(text: line, isError: false)];
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException {
      return [(text: line, isError: false)];
    }
    if (decoded is! List) return [(text: line, isError: false)];
    return [
      for (final m in decoded.whereType<Map<String, Object?>>())
        ..._handleMessage(m),
    ];
  }

  List<RunnerLine> _handleMessage(Map<String, Object?> m) {
    final id = m['id'];
    if (m['event'] == null && id is int) {
      _pending.remove(id)?.complete(m);
      return const [];
    }
    final params = (m['params'] as Map?)?.cast<String, Object?>() ?? const {};
    String? str(String key) => params[key] as String?;
    switch (m['event']) {
      case 'app.start':
        appId = str('appId');
        return [
          (
            text:
                'Launching on ${str('deviceId') ?? 'device'} '
                '(${str('mode') ?? 'debug'})…',
            isError: false,
          ),
        ];
      case 'app.debugPort':
        vmServiceUri = str('wsUri');
        return vmServiceUri == null
            ? const []
            : [(text: 'VM service: $vmServiceUri', isError: false)];
      case 'app.webLaunchUrl':
        webUrl = str('url');
        return webUrl == null
            ? const []
            : [(text: 'App URL: $webUrl', isError: false)];
      case 'app.started':
        return const [
          (text: 'App started. Hot reload is ready.', isError: false),
        ];
      case 'app.log':
        final isError = params['error'] == true;
        return [
          for (final l in const LineSplitter().convert(str('log') ?? ''))
            (text: l, isError: isError),
        ];
      case 'app.progress':
        final msg = str('message');
        return msg == null || msg.isEmpty
            ? const []
            : [(text: msg, isError: false)];
      case 'daemon.logMessage':
        final level = str('level');
        final msg = str('message') ?? '';
        if (level == 'trace' || msg.isEmpty) return const [];
        return [(text: msg, isError: level == 'error')];
      case 'app.stop':
        final error = str('error');
        appId = null;
        return [
          (
            text: error == null ? 'App stopped.' : 'App stopped: $error',
            isError: error != null,
          ),
        ];
      default:
        return const [];
    }
  }

  /// Hot reload ([full] false) or hot restart; waits for the tool's answer.
  Future<FlutterActionResult> restart({
    required bool full,
    Duration timeout = const Duration(minutes: 2),
  }) async {
    final id = appId;
    final what = full ? 'Hot restart' : 'Hot reload';
    if (id == null) {
      return (ok: false, message: '$what: the app has not started yet.');
    }
    final watch = Stopwatch()..start();
    final Map<String, Object?> reply;
    try {
      reply = await _call('app.restart', {
        'appId': id,
        'fullRestart': full,
        'pause': false,
        'reason': 'manual',
      }, timeout);
    } on TimeoutException {
      return (ok: false, message: '$what got no answer from Flutter.');
    } on StateError catch (e) {
      return (ok: false, message: '$what failed: ${e.message}');
    }
    final error = reply['error'];
    final result = (reply['result'] as Map?)?.cast<String, Object?>();
    final code = result?['code'] as int? ?? 0;
    final message = (result?['message'] as String? ?? '').trim();
    if (error != null || code != 0) {
      final why = error?.toString() ?? message;
      return (ok: false, message: '$what failed: $why');
    }
    final ms = watch.elapsedMilliseconds;
    return (
      ok: true,
      message: message.isEmpty ? '$what done in $ms ms.' : '$what: $message',
    );
  }

  /// Asks the tool to stop the app. Returns false if it didn't answer.
  Future<bool> stopApp({Duration timeout = const Duration(seconds: 5)}) async {
    final id = appId;
    if (id == null) return false;
    try {
      await _call('app.stop', {'appId': id}, timeout);
      return true;
    } on Object {
      return false;
    }
  }

  /// Fails every waiting request; call when the process exits.
  void close() {
    for (final c in _pending.values) {
      c.completeError(StateError('the Flutter tool exited'));
    }
    _pending.clear();
    appId = null;
  }

  Future<Map<String, Object?>> _call(
    String method,
    Map<String, Object?> params,
    Duration timeout,
  ) async {
    final id = _nextId++;
    final reply = Completer<Map<String, Object?>>();
    _pending[id] = reply;
    _send(
      jsonEncode([
        {'id': id, 'method': method, 'params': params},
      ]),
    );
    try {
      return await reply.future.timeout(timeout);
    } finally {
      _pending.remove(id);
    }
  }
}
