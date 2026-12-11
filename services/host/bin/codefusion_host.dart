import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_access_token.dart';
import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:codefusion_host/src/routing/host_routing_handler.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:core/io.dart';
import 'package:drift/native.dart';
import 'package:persistence/persistence.dart';

import 'src/login_shell_env.dart';

Future<void> main(List<String> args) async {
  // Whoever started the Host (the app, the login item, a launcher, a
  // script) may have given it a minimal PATH: run again with the login
  // shell's PATH so provider CLIs, git and flutter are found.
  await LoginShellEnv.relaunchIfNeeded(args);
  // CODEFUSION_DATA_DIR lets a second (test) Host keep its own database
  // while still running the provider CLIs as this user.
  final platform = PlatformEnv.current;
  final dataDir = Directory(platform.dataDir);
  if (!dataDir.existsSync()) dataDir.createSync(recursive: true);
  final logPath =
      Platform.environment['CODEFUSION_HOST_LOG'] ??
      platform.paths.join(dataDir.path, 'host.log');
  final log = HostLog(logPath)..rotateIfLarge();

  // An error nothing else caught is written to the log instead of only to a
  // terminal that may not exist; the Host keeps serving other requests.
  await runZonedGuarded(
    () => _run(dataDir, logPath, log),
    (e, st) =>
        log.error('uncaught', 'unhandled Host error', error: e, stack: st),
  );
}

Future<void> _run(Directory dataDir, String logPath, HostLog log) async {
  log.info('host', 'starting (pid $pid)');
  log.info('host', LoginShellEnv.describe(Platform.environment));

  final db = CodeFusionDatabase(
    NativeDatabase(File('${dataDir.path}/codefusion.db')),
  );
  final tokenFile = File('${dataDir.path}${Platform.pathSeparator}host_token');
  final accessToken = await HostAccessToken.loadOrCreate(
    tokenFile,
    override: Platform.environment['CODEFUSION_HOST_TOKEN'],
  );
  final host = CodeFusionHostService(
    db: db,
    accessToken: accessToken,
    routing: HostRoutingHandler(
      configStore: RouterConfigStore(File('${dataDir.path}/router.json')),
    ),
    permissionStore: PermissionStore(File('${dataDir.path}/permissions.json')),
    hostLogPath: logPath,
    setupStateFile: File('${dataDir.path}/setup.json'),
    turnFilesFile: File('${dataDir.path}/turn_files.json'),
    identityFile: File('${dataDir.path}/host_identity.json'),
    remoteConfigFile: File('${dataDir.path}/remote.json'),
    attachmentsDir: Directory('${dataDir.path}/attachments'),
  );
  final port =
      int.tryParse(Platform.environment['CODEFUSION_HOST_PORT'] ?? '') ?? 7420;

  try {
    await host.start(port: port);
  } on SocketException catch (e) {
    // Usually another Host already owns the port (the app started one and
    // the login item started a second). Exit instead of idling.
    log.error('host', 'could not listen on port $port', error: e);
    await db.close();
    exit(2);
  }
  log.info('host', 'listening on 127.0.0.1:${host.port}');
  stdout.writeln('CodeFusion Host listening on ws://127.0.0.1:${host.port}');
  stdout.writeln(
    Platform.environment['CODEFUSION_HOST_TOKEN']?.trim().isNotEmpty == true
        ? 'Access token: from CODEFUSION_HOST_TOKEN'
        : 'Access token: ${tokenFile.path}. CodeFusion on this computer '
              'reads it itself; a phone gets it from the QR code in '
              'Settings > Connect phone.',
  );

  // SIGINT from a terminal; SIGTERM from the app ("Restart Host", or quit
  // with "keep running" off), launchd or pkill. Windows can't watch SIGTERM
  // (it throws); there SIGHUP is the Host's console window closing.
  var stopping = false;
  final signals = Platform.isWindows
      ? [ProcessSignal.sigint, ProcessSignal.sighup]
      : [ProcessSignal.sigint, ProcessSignal.sigterm];
  for (final signal in signals) {
    signal.watch().listen((_) async {
      if (stopping) return;
      stopping = true;
      log.info('host', 'stopping (${signal.name})');
      await host.stop();
      await db.close();
      exit(0);
    });
  }
}
