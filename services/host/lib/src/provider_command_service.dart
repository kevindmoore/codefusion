import 'dart:async';

import 'package:core/core.dart';
import 'package:providers/providers.dart';

/// The slash commands each provider offers in a folder, asked of its CLI and
/// kept for [maxAge], so typing `/` doesn't start a CLI every time.
class ProviderCommandService {
  ProviderCommandService({
    required this.providerRegistry,
    this.maxAge = const Duration(minutes: 10),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ProviderRegistry providerRegistry;
  final Duration maxAge;
  final DateTime Function() _now;

  final _cache =
      <String, ({DateTime at, Future<List<SlashCommand>> commands})>{};

  /// Empty when the provider takes no slash commands or its CLI could not
  /// be asked; a failed lookup is not kept, so the next one tries again.
  Future<List<SlashCommand>> commandsFor(
    ProviderKind provider,
    String workingDirectory,
  ) {
    final adapter = providerRegistry.get(provider);
    if (adapter is! SlashCommandSource) return Future.value(const []);
    final key = '${provider.name}\u0000$workingDirectory';
    final cached = _cache[key];
    if (cached != null && _now().difference(cached.at) < maxAge) {
      return cached.commands;
    }
    final lookup = (adapter as SlashCommandSource)
        .listCommands(workingDirectory)
        .then((commands) {
          if (commands.isEmpty) _cache.remove(key);
          return commands;
        })
        .catchError((Object _) {
          _cache.remove(key);
          return const <SlashCommand>[];
        });
    _cache[key] = (at: _now(), commands: lookup);
    return lookup;
  }
}
