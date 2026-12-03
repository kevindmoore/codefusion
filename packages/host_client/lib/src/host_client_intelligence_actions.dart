import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

extension HostClientIntelligenceActions on HostClient {
  Future<List<MemoryEntry>> listMemory({String? projectId}) async {
    final res = await request(HostMethods.memoryList, {
      'projectId': ?projectId,
    });
    final items = (res['entries'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(MemoryEntry.fromJson).toList();
  }

  Future<MemoryEntry> saveMemory(MemoryEntry entry) async {
    final res = await request(HostMethods.memorySave, {
      'entry': entry.toJson(),
    });
    return MemoryEntry.fromJson((res['entry'] as Map).cast<String, Object?>());
  }

  Future<void> deleteMemory(String id) async {
    await request(HostMethods.memoryDelete, {'id': id});
  }

  Future<IntelligenceStatus> getIntelligenceStatus() async {
    final res = await request(HostMethods.intelligenceStatus);
    return IntelligenceStatus.fromJson(
      (res['status'] as Map).cast<String, Object?>(),
    );
  }

  Future<IntelligenceStatus> configureIntelligence({
    required bool enabled,
    required IntelligenceMode mode,
  }) async {
    final res = await request(HostMethods.intelligenceConfigure, {
      'enabled': enabled,
      'mode': mode.name,
    });
    return IntelligenceStatus.fromJson(
      (res['status'] as Map).cast<String, Object?>(),
    );
  }
}
