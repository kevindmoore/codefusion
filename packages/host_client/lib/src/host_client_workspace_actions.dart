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

  /// Runs the vendor installer for setup row [id] on the Host, calling
  /// [onOutput] with its output as it comes. Answers when it ends with the
  /// row checked again and what to run to sign in.
  Future<({int exitCode, bool cancelled, SetupItem item, String? signIn})>
  installSetupItem(String id, void Function(String text) onOutput) async {
    final sub = events
        .where(
          (e) =>
              e.method == HostMethods.eventSetupInstallOutput &&
              e.payload['id'] == id,
        )
        .listen((e) => onOutput(e.payload['text'] as String? ?? ''));
    try {
      final res = await request(HostMethods.setupInstall, {'id': id});
      return (
        exitCode: res['exitCode'] as int? ?? -1,
        cancelled: res['cancelled'] as bool? ?? false,
        item: SetupItem.fromJson((res['item'] as Map).cast<String, Object?>()),
        signIn: res['signIn'] as String?,
      );
    } finally {
      await sub.cancel();
    }
  }

  /// Stops a running [installSetupItem].
  Future<void> cancelSetupInstall(String id) async {
    await request(HostMethods.setupInstallCancel, {'id': id});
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
