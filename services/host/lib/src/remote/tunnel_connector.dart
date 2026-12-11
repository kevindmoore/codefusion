import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_log.dart';
import 'package:core/io.dart';

/// Runs Cloudflare's free quick tunnel (`cloudflared`) so a phone away from
/// home can reach this Host's phone listener without a VPS, a domain or an
/// account.
///
/// The tunnel only forwards bytes to the listener, and every connection must
/// complete the Noise handshake with the Host's key, so Cloudflare cannot
/// read or change the session. The address is new each time the tunnel
/// starts, so the QR code has to be shown again after a restart.
class TunnelConnector {
  TunnelConnector({
    required this.port,
    required this.log,
    this.executable,
    this.restartDelay = const Duration(seconds: 5),
    this.onAddress,
  });

  /// Called with each new phone address ([phoneUri]) once the tunnel is up.
  final void Function(Uri phoneUri)? onAddress;

  /// The local listener port the tunnel forwards to.
  final int port;
  final HostLog log;

  /// Path to `cloudflared`; found automatically when null.
  final String? executable;
  final Duration restartDelay;

  static final _urlPattern = RegExp(r'https://[a-z0-9-]+\.trycloudflare\.com');
  static String get installHint => PlatformEnv.current.isWindows
      ? 'cloudflared is not installed. In PowerShell run: '
            'winget install --id Cloudflare.cloudflared'
      : 'cloudflared is not installed. In Terminal run: brew install cloudflared';

  /// `off`, `starting`, `connected` or `offline`.
  String status = 'off';
  String? lastError;

  /// The `https://….trycloudflare.com` address, once the tunnel is up.
  Uri? publicUri;

  Process? _process;
  Timer? _retry;
  bool _stopped = true;
  int _generation = 0;
  final List<String> _recent = [];

  /// The `wss://` address phones connect to, once the tunnel is up.
  Uri? get phoneUri {
    final uri = publicUri;
    return uri == null ? null : Uri(scheme: 'wss', host: uri.host);
  }

  /// The first `cloudflared` found on the PATH or in the usual install
  /// folders. A Host started from an app may not inherit the shell's PATH.
  static Future<String?> findExecutable() async {
    final env = PlatformEnv.current;
    return env.findExecutable(
      'cloudflared',
      extraDirs: env.isWindows
          ? [
              env.paths.join(
                env.env['ProgramFiles(x86)'] ?? r'C:\Program Files (x86)',
                'cloudflared',
              ),
            ]
          : const ['/opt/homebrew/bin', '/usr/local/bin'],
    );
  }

  void start() {
    if (!_stopped) return;
    _stopped = false;
    unawaited(_launch(++_generation));
  }

  Future<void> stop() async {
    _stopped = true;
    _generation++;
    _retry?.cancel();
    _retry = null;
    final process = _process;
    _process = null;
    status = 'off';
    lastError = null;
    publicUri = null;
    if (process != null) {
      // The whole tree: on Windows a wrapper's children outlive it.
      ProcessStopper.stop(process);
      await process.exitCode.timeout(
        const Duration(seconds: 3),
        onTimeout: () {
          ProcessStopper.stop(process, force: true);
          return -1;
        },
      );
    }
  }

  Future<void> _launch(int generation) async {
    status = 'starting';
    lastError = null;
    publicUri = null;
    _recent.clear();
    final exe = executable ?? await findExecutable();
    if (generation != _generation) return;
    if (exe == null) {
      _fail(installHint, retry: false);
      return;
    }
    final Process process;
    try {
      process = await Process.start(exe, [
        'tunnel',
        '--no-autoupdate',
        '--url',
        'http://127.0.0.1:$port',
      ]);
    } on ProcessException catch (e) {
      if (generation == _generation) _fail('Could not start cloudflared: $e');
      return;
    }
    if (generation != _generation) {
      ProcessStopper.stop(process);
      return;
    }
    _process = process;
    log.info('remote', 'tunnel starting for port $port');
    for (final stream in [process.stdout, process.stderr]) {
      stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) => _onLine(generation, line));
    }
    final code = await process.exitCode;
    if (generation != _generation) return;
    _process = null;
    final detail = _recent.isEmpty ? '' : ': ${_recent.last}';
    _fail('cloudflared stopped (exit $code)$detail');
  }

  void _onLine(int generation, String line) {
    if (generation != _generation) return;
    _recent.add(line.trim());
    if (_recent.length > 5) _recent.removeAt(0);
    if (publicUri != null) return;
    final match = _urlPattern.firstMatch(line);
    if (match == null) return;
    publicUri = Uri.parse(match.group(0)!);
    status = 'connected';
    lastError = null;
    log.info('remote', 'tunnel ready at ${publicUri!.host}');
    onAddress?.call(phoneUri!);
  }

  void _fail(String message, {bool retry = true}) {
    status = 'offline';
    lastError = message;
    publicUri = null;
    log.warn('remote', message);
    if (retry && !_stopped) {
      final generation = _generation;
      _retry = Timer(restartDelay, () {
        if (generation == _generation && !_stopped) {
          unawaited(_launch(++_generation));
        }
      });
    }
  }
}
