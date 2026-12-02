import 'package:connectivity/connectivity.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:signals/signals_flutter.dart';

class MobileRemoteStore {
  MobileRemoteStore([this._client]);

  HostClient? _client;

  final isConnected = signal<bool>(false);
  final hostEndpoint = signal<String>('ws://127.0.0.1:7420');
  final projects = signal<List<Project>>([]);
  final selectedProjectId = signal<String?>(null);
  final conversations = signal<List<Conversation>>([]);
  final selectedConversationId = signal<String?>(null);
  final messages = signal<List<String>>([]);
  final pendingPermission = signal<({String id, String tool, String desc})?>(
    null,
  );
  final changedFiles = signal<List<GitChangedFile>>([]);
  final selectedFilePath = signal<String?>(null);
  final hunksByFile = signal<Map<String, List<DiffHunk>>>({});
  final runners = signal<List<RunnerConfig>>([]);
  final runnerStatuses = signal<Map<String, ProcessStatus>>({});
  final runnerLogs = signal<List<String>>([]);

  Future<void> pairAndConnect(String offerUri) async {
    final offer = PairingCodec.decodeOfferFragment(offerUri);
    hostEndpoint.value = offer.hostEndpoint;
    final client = HostClient(Uri.parse(offer.hostEndpoint));
    await client.connect();
    _client = client;
    isConnected.value = true;
    projects.value = await client.listProjects();
    if (projects.value.isNotEmpty) {
      await selectProject(projects.value.first.id);
    }
  }

  Future<void> selectProject(String projectId) async {
    selectedProjectId.value = projectId;
    if (_client != null && _client!.isConnected) {
      conversations.value = await _client!.listConversations(projectId);
      runners.value = await _client!.listRunners(projectId);
    }
  }

  Future<void> sendInstruction(String text) async {
    messages.value = [...messages.value, 'You: $text'];
    final cid = selectedConversationId.value;
    if (cid != null && _client != null && _client!.isConnected) {
      await _client!.sendMessage(cid, text);
    }
  }

  Future<void> respondPermission(bool allow) async {
    final perm = pendingPermission.value;
    if (perm == null) return;
    pendingPermission.value = null;
    if (_client != null && _client!.isConnected) {
      await _client!.respondToPermission(perm.id, allow);
    }
  }

  Future<void> toggleRunner(RunnerConfig runner) async {
    final running = runnerStatuses.value[runner.id] == ProcessStatus.running;
    runnerStatuses.value = {
      ...runnerStatuses.value,
      runner.id: running ? ProcessStatus.cancelled : ProcessStatus.running,
    };
    if (_client != null && _client!.isConnected) {
      if (running) {
        await _client!.stopRunner(runner.id);
      } else {
        await _client!.startRunner(runner);
      }
    }
  }
}
