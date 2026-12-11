/// Platform helpers that need `dart:io`, kept out of `core.dart` so the web
/// build (which can't use `dart:io`) can still import `core.dart`.
library;

export 'src/io/platform_commands.dart';
export 'src/io/platform_env.dart';
export 'src/io/process_stopper.dart';
export 'src/io/process_command.dart';
