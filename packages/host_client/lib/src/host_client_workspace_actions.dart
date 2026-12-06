import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// First-run setup status and saved panel layouts.
extension HostClientWorkspaceActions on HostClient {
  /// What this Mac has installed for CodeFusion, and when setup was finished
  /// (`null` if never).
  Future<({List<SetupItem> items, DateTime? completedAt})> setupStatus() async {
    final res = await request(HostMethods.setupStatus);
    final items = (res['items'] as List? ?? const [])
        .cast<Map<String, Object?>>()
        .map(SetupItem.fromJson)
        .toList();
    final at = res['completedAt'] as String?;
    return (items: items, completedAt: at == null ? null : DateTime.parse(at));
  }

  Future<void> completeSetup() async {
    await request(HostMethods.setupComplete);
  }

  Future<String?> loadLayoutJson(String id) async =>
      (await request(HostMethods.layoutGet, {'id': id}))['layoutJson']
          as String?;

  Future<void> saveLayoutJson({
    required String id,
    required String name,
    required String layoutJson,
    String? projectId,
  }) => request(HostMethods.layoutSave, {
    'id': id,
    'name': name,
    'layoutJson': layoutJson,
    'projectId': ?projectId,
  });
}
