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
