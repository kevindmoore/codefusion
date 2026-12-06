import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_access_token.dart';
import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:codefusion_host/src/routing/host_routing_handler.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:drift/native.dart';
import 'package:persistence/persistence.dart';

Future<void> main(List<String> args) async {
  final home = Platform.environment['HOME'] ?? '.';
  final dataDir = Directory('$home/.codefusion');
  if (!dataDir.existsSync()) dataDir.createSync(recursive: true);
  final logPath =
      Platform.environment['CODEFUSION_HOST_LOG'] ?? '${dataDir.path}/host.log';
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

  final db = CodeFusionDatabase(
    NativeDatabase(File('${dataDir.path}/codefusion.db')),
  );
  final tokenFile = File('${dataDir.path}/host_token');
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

  await host.start(port: port);
  stdout.writeln('CodeFusion Host listening on ws://127.0.0.1:${host.port}');
  stdout.writeln(
    Platform.environment['CODEFUSION_HOST_TOKEN']?.trim().isNotEmpty == true
        ? 'Access token: from CODEFUSION_HOST_TOKEN'
        : 'Access token: ${tokenFile.path} (enter it in Connect to Host)',
  );

  ProcessSignal.sigint.watch().listen((_) async {
    await host.stop();
    await db.close();
    exit(0);
  });
}
