import 'dart:async';

import 'package:core/core.dart';
import 'package:providers/src/provider_turn_request.dart';

export 'context_handoff_builder.dart';
export 'provider_registry.dart';
export 'provider_turn_request.dart';

abstract interface class AiProviderAdapter {
  ProviderCapabilities get capabilities;

  Future<bool> isAvailable();

  Stream<AgentEvent> runTurn(ProviderTurnRequest request);

  Future<void> cancel(String conversationId);
}

/// An adapter whose provider takes slash commands (`/compact`) as a turn's
/// prompt.
abstract interface class SlashCommandSource {
  /// The commands the provider offers in [workingDirectory]. Asked of the
  /// CLI itself where it can say, without running a model turn.
  Future<List<SlashCommand>> listCommands(String workingDirectory);
}
