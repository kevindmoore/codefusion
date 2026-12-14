// Prints the slash commands each provider CLI offers in a folder, the way
// the Host looks them up for the composer. No model turn is run.
//
//   dart run tool/list_commands.dart [folder]   (from packages/providers)
import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/providers.dart';

Future<void> main(List<String> args) async {
  final folder = args.isEmpty ? Directory.current.path : args.first;
  final registry = createDefaultProviderRegistry();
  for (final kind in ProviderKind.values) {
    final adapter = registry.get(kind);
    if (adapter is! SlashCommandSource) continue;
    if (!await adapter!.isAvailable()) {
      stdout.writeln('${kind.name}: not installed');
      continue;
    }
    final watch = Stopwatch()..start();
    try {
      final commands = await (adapter as SlashCommandSource).listCommands(
        folder,
      );
      stdout.writeln(
        '${kind.name}: ${commands.length} commands '
        '(${watch.elapsedMilliseconds} ms)',
      );
      for (final c in commands) {
        final hint = c.argumentHint.isEmpty ? '' : ' ${c.argumentHint}';
        final text = c.description.length > 60
            ? '${c.description.substring(0, 60)}…'
            : c.description;
        stdout.writeln('  /${c.name}$hint  $text');
      }
    } catch (e) {
      stdout.writeln('${kind.name}: failed: $e');
    }
  }
  exit(0);
}
