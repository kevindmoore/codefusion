import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// Providers, their models, switching and cancelling agents, and the Host
/// log.
extension HostClientProviderActions on HostClient {
  /// Reads the tail of the Host's own log file through the Host, so clients
  /// never need filesystem access to the Host's data directory.
  Future<({String? path, bool exists, List<String> lines})> tailHostLog({
    int maxLines = 400,
  }) async {
    final res = await request(HostMethods.hostLogTail, {'maxLines': maxLines});
    return (
      path: res['path'] as String?,
      exists: res['exists'] == true,
      lines: (res['lines'] as List? ?? const []).cast<String>(),
    );
  }

  Future<List<ProviderCapabilities>> listProviders() async {
    final res = await request(HostMethods.providerList);
    final items = (res['providers'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(ProviderCapabilities.fromJson).toList();
  }

  Future<List<({String id, String label, List<String> levels})>>
  listProviderModels(ProviderKind provider) async {
    final res = await request(HostMethods.providerModels, {
      'provider': provider.name,
    });
    final items = (res['models'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return [
      for (final item in items)
        (
          id: item['id'] as String? ?? '',
          label: item['label'] as String? ?? (item['id'] as String? ?? ''),
          levels: ((item['levels'] as List?) ?? const [])
              .whereType<String>()
              .toList(),
        ),
    ];
  }

  /// The slash commands [provider] offers in [workingDirectory].
  Future<List<SlashCommand>> listProviderCommands(
    ProviderKind provider,
    String workingDirectory,
  ) async {
    final res = await request(HostMethods.providerCommands, {
      'provider': provider.name,
      'workingDirectory': workingDirectory,
    });
    return [
      for (final item in (res['commands'] as List? ?? const []))
        if (item is Map) SlashCommand.fromJson(item.cast<String, Object?>()),
    ];
  }

  Future<({Conversation conversation, String handoffPrompt})> switchProvider({
    required Conversation conversation,
    required ProviderKind toProvider,
    List<String> recentMessages = const [],
    List<String> modifiedFiles = const [],
  }) async {
    final res = await request(HostMethods.conversationSwitchProvider, {
      'conversation': conversation.toJson(),
      'toProvider': toProvider.name,
      'recentMessages': recentMessages,
      'modifiedFiles': modifiedFiles,
    });
    return (
      conversation: Conversation.fromJson(
        (res['conversation'] as Map).cast<String, Object?>(),
      ),
      handoffPrompt: res['handoffPrompt'] as String? ?? '',
    );
  }

  Future<void> cancelAgent(String conversationId, ProviderKind provider) async {
    await request(HostMethods.agentCancel, {
      'conversationId': conversationId,
      'provider': provider.name,
    });
  }
}
