import 'dart:async';
import 'dart:io';

import 'package:codefusion_relay/codefusion_relay.dart';

/// Runs the relay. `--port` / `RELAY_PORT` (default 8080) and `--address` /
/// `RELAY_ADDRESS` (default 127.0.0.1, behind a TLS reverse proxy).
Future<void> main(List<String> args) async {
  final env = Platform.environment;
  final portText = _option(args, '--port') ?? env['RELAY_PORT'] ?? '8080';
  final addressText =
      _option(args, '--address') ?? env['RELAY_ADDRESS'] ?? '127.0.0.1';

  final port = int.tryParse(portText);
  final address = InternetAddress.tryParse(addressText);
  if (port == null || port < 0 || port > 65535 || address == null) {
    stderr.writeln(
      'Usage: codefusion_relay [--port <port>] [--address <ip>]\n'
      'Got port "$portText", address "$addressText".',
    );
    exitCode = 64;
    return;
  }

  final relay = RelayServer();
  await relay.start(address: address, port: port);
  stdout.writeln(
    'CodeFusion relay listening on ${address.address}:${relay.port}',
  );

  var stopping = false;
  Future<void> shutDown(ProcessSignal signal) async {
    if (stopping) return;
    stopping = true;
    stdout.writeln('Stopping relay ($signal)');
    await relay.stop();
    exit(0);
  }

  ProcessSignal.sigint.watch().listen(shutDown);
  if (!Platform.isWindows) ProcessSignal.sigterm.watch().listen(shutDown);
}

/// Reads `--name value` or `--name=value` from [args].
String? _option(List<String> args, String name) {
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == name && i + 1 < args.length) return args[i + 1];
    if (arg.startsWith('$name=')) return arg.substring(name.length + 1);
  }
  return null;
}
