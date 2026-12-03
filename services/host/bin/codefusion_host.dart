import 'dart:io';

import 'package:codefusion_host/src/host_access_token.dart';
import 'package:codefusion_host/src/host_service.dart';
import 'package:drift/native.dart';
import 'package:persistence/persistence.dart';

Future<void> main(List<String> args) async {
  final home = Platform.environment['HOME'] ?? '.';
  final dataDir = Directory('$home/.codefusion');
  if (!dataDir.existsSync()) dataDir.createSync(recursive: true);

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
    hostLogPath:
        Platform.environment['CODEFUSION_HOST_LOG'] ??
        '${dataDir.path}/host.log',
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
