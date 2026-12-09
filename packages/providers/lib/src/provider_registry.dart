import 'package:core/core.dart';
import 'package:providers/src/provider_adapter.dart';

class ProviderRegistry {
  final Map<ProviderKind, AiProviderAdapter> _adapters = {};

  void register(AiProviderAdapter adapter) {
    _adapters[adapter.capabilities.kind] = adapter;
  }

  AiProviderAdapter? get(ProviderKind kind) => _adapters[kind];

  List<ProviderCapabilities> listCapabilities() =>
      _adapters.values.map((a) => a.capabilities).toList();
}
