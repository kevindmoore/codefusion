import 'dart:io';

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
  final host = CodeFusionHostService(db: db);
  final port =
      int.tryParse(Platform.environment['CODEFUSION_HOST_PORT'] ?? '') ?? 7420;

  await host.start(port: port);
  stdout.writeln('CodeFusion Host listening on ws://127.0.0.1:${host.port}');

  ProcessSignal.sigint.watch().listen((_) async {
    await host.stop();
    await db.close();
    exit(0);
  });
}
