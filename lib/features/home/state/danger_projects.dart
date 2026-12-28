import 'package:host_client/host_client.dart';
import 'package:signals/signals_flutter.dart';

/// Which projects are in danger mode. The Host keeps the list, so it survives a
/// restart and is the same on the desktop and the phone; this is the app's
/// copy of it.
class DangerProjects {
  DangerProjects(this._client);

  final HostClient _client;
  final ids = signal<Set<String>>({});

  /// Choices the Host has not confirmed, made while it was away.
  final _unsent = <String, bool>{};

  /// Turns danger mode on or off for a project, here and on the Host.
  Future<void> set(String projectId, {required bool enabled}) async {
    apply(projectId, enabled: enabled);
    _unsent[projectId] = enabled;
    await _send(projectId, enabled);
  }

  /// Applies a change the Host reported.
  void apply(String projectId, {required bool enabled}) {
    final next = {...ids.value};
    if (enabled ? next.add(projectId) : next.remove(projectId)) {
      ids.value = next;
    }
  }

  /// Sends what the Host missed, then takes its list. An older Host keeps
  /// none: the app then goes on answering prompts itself.
  Future<void> sync() async {
    for (final e in _unsent.entries.toList()) {
      await _send(e.key, e.value);
    }
    try {
      final onHost = await _client.dangerProjects();
      if (onHost == null) return;
      ids.value = onHost;
      _unsent.forEach((id, enabled) => apply(id, enabled: enabled));
    } catch (_) {}
  }

  Future<void> _send(String projectId, bool enabled) async {
    if (!_client.isConnected) return;
    try {
      await _client.setDangerProject(projectId, enabled: enabled);
      if (_unsent[projectId] == enabled) _unsent.remove(projectId);
    } catch (_) {
      // Kept in [_unsent] for the next connect.
    }
  }
}
