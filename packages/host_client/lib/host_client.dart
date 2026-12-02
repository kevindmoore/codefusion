import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

export 'src/host_client_git_actions.dart';

class HostClient {
  HostClient(this.uri);

  final Uri uri;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  int _reqCounter = 0;
  int _lastSeenSeq = 0;

  final Map<String, Completer<Map<String, Object?>>> _pending = {};
  final _eventsController = StreamController<HostEnvelope>.broadcast();

  Stream<HostEnvelope> get events => _eventsController.stream;
  int get lastSeenSeq => _lastSeenSeq;
  bool get isConnected => _channel != null;

  Future<void> connect({bool resumeEvents = false}) async {
    final channel = WebSocketChannel.connect(uri);
    await channel.ready;
    _channel = channel;

    _sub = channel.stream.listen(
      (raw) {
        final jsonMap = (jsonDecode(raw as String) as Map)
            .cast<String, Object?>();
        final env = HostEnvelope.fromJson(jsonMap);
        if (env.type == HostEnvelopeType.event) {
          final seq = env.seq ?? 0;
          if (seq > _lastSeenSeq) {
            _lastSeenSeq = seq;
            _eventsController.add(env);
          }
          return;
        }
        final reqId = env.requestId;
        if (reqId != null) {
          final completer = _pending.remove(reqId);
          if (env.type == HostEnvelopeType.error) {
            completer?.completeError(
              StateError(env.payload['message'] as String? ?? 'Host error'),
            );
          } else {
            completer?.complete(env.payload);
          }
        }
      },
      onDone: () {
        _channel = null;
      },
      onError: (_) {
        _channel = null;
      },
    );

    if (resumeEvents && _lastSeenSeq > 0) {
      await request(HostMethods.eventsResume, {'afterSeq': _lastSeenSeq});
    }
  }

  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) {
    final channel = _channel;
    if (channel == null) {
      return Future.error(StateError('HostClient is not connected'));
    }
    final id = 'req-${++_reqCounter}';
    final completer = Completer<Map<String, Object?>>();
    _pending[id] = completer;

    final env = HostEnvelope(
      type: HostEnvelopeType.request,
      method: method,
      requestId: id,
      payload: payload,
    );
    channel.sink.add(jsonEncode(env.toJson()));
    return completer.future;
  }

  Future<List<Project>> listProjects() async {
    final res = await request(HostMethods.projectList);
    final items = (res['projects'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(Project.fromJson).toList();
  }

  Future<Project> addProject(String rootPath, {String? name}) async {
    final res = await request(HostMethods.projectAdd, {
      'rootPath': rootPath,
      'name': ?name,
    });
    return Project.fromJson((res['project'] as Map).cast<String, Object?>());
  }

  Future<Project> updateProject(Project project) async {
    final res = await request(HostMethods.projectUpdate, {
      'project': project.toJson(),
    });
    return Project.fromJson((res['project'] as Map).cast<String, Object?>());
  }

  Future<void> removeProject(String id) =>
      request(HostMethods.projectRemove, {'id': id});

  Future<List<Conversation>> listConversations(String projectId) async {
    final res = await request(HostMethods.conversationList, {
      'projectId': projectId,
    });
    final items = (res['conversations'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(Conversation.fromJson).toList();
  }

  Future<Conversation> createConversation({
    required String projectId,
    required String title,
    ProviderKind provider = ProviderKind.claudeCode,
  }) async {
    final res = await request(HostMethods.conversationCreate, {
      'projectId': projectId,
      'title': title,
      'provider': provider.name,
    });
    return Conversation.fromJson(
      (res['conversation'] as Map).cast<String, Object?>(),
    );
  }

  Future<Conversation> updateConversation(Conversation conversation) async {
    final res = await request(HostMethods.conversationUpdate, {
      'conversation': conversation.toJson(),
    });
    return Conversation.fromJson(
      (res['conversation'] as Map).cast<String, Object?>(),
    );
  }

  Future<void> deleteConversation(String id) async {
    await request(HostMethods.conversationDelete, {'id': id});
  }

  Future<List<ConversationMessage>> listConversationMessages(
    String conversationId,
  ) async {
    final res = await request(HostMethods.conversationMessages, {
      'conversationId': conversationId,
    });
    final items = (res['messages'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(ConversationMessage.fromJson).toList();
  }

  Future<void> sendMessage(
    String conversationId,
    String text, {
    bool executeProvider = false,
    ProviderKind? provider,
    String? workingDirectory,
    String? nativeSessionId,
    String? model,
    String? effort,
  }) async {
    await request(HostMethods.conversationSend, {
      'conversationId': conversationId,
      'text': text,
      'executeProvider': executeProvider,
      if (provider != null) 'provider': provider.name,
      'workingDirectory': ?workingDirectory,
      'nativeSessionId': ?nativeSessionId,
      'model': ?model,
      'effort': ?effort,
    });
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

  Future<GitBaseline> captureBaseline({
    required String assignmentId,
    required String repositoryDir,
    required String executionDir,
    String? worktreePath,
  }) async {
    final res = await request(HostMethods.gitCaptureBaseline, {
      'assignmentId': assignmentId,
      'repositoryDir': repositoryDir,
      'executionDir': executionDir,
      'worktreePath': ?worktreePath,
    });
    return GitBaseline.fromJson(
      (res['baseline'] as Map).cast<String, Object?>(),
    );
  }

  Future<List<GitChangedFile>> getChangedFiles(
    String executionDir,
    String baseSha,
  ) async {
    final res = await request(HostMethods.gitGetChanges, {
      'executionDir': executionDir,
      'baseSha': baseSha,
    });
    final items = (res['files'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(GitChangedFile.fromJson).toList();
  }

  Future<List<DiffHunk>> getFileDiff(
    String executionDir,
    String baseSha,
    String filePath,
  ) async {
    final res = await request(HostMethods.gitGetFileDiff, {
      'executionDir': executionDir,
      'baseSha': baseSha,
      'filePath': filePath,
    });
    final items = (res['hunks'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(DiffHunk.fromJson).toList();
  }

  Future<List<GitWorktreeInfo>> listWorktrees(String rootPath) async {
    final res = await request(HostMethods.projectWorktrees, {
      'rootPath': rootPath,
    });
    final items = (res['worktrees'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(GitWorktreeInfo.fromJson).toList();
  }

  Future<List<Map<String, String>>> getGitLog(
    String executionDir, {
    int limit = 25,
  }) async {
    final res = await request(HostMethods.gitLog, {
      'executionDir': executionDir,
      'limit': limit,
    });
    final items = (res['commits'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return [
      for (final item in items)
        item.map((k, v) => MapEntry(k, v?.toString() ?? '')),
    ];
  }

  Future<GitWorktreeInfo> createWorktree({
    required String repoDir,
    required String branchName,
    required String targetPath,
  }) async {
    final res = await request(HostMethods.gitCreateWorktree, {
      'repoDir': repoDir,
      'branchName': branchName,
      'targetPath': targetPath,
    });
    return GitWorktreeInfo.fromJson(
      (res['worktree'] as Map).cast<String, Object?>(),
    );
  }

  Future<void> removeWorktree({
    required String repoDir,
    required String worktreePath,
  }) async {
    await request(HostMethods.gitRemoveWorktree, {
      'repoDir': repoDir,
      'worktreePath': worktreePath,
    });
  }

  Future<void> openInExternalTool({
    required String toolId,
    required String targetPath,
    String? projectRoot,
    int? line,
    int? column,
  }) async {
    await request(HostMethods.externalToolOpen, {
      'toolId': toolId,
      'targetPath': targetPath,
      'projectRoot': ?projectRoot,
      'line': ?line,
      'column': ?column,
    });
  }

  Future<List<DevelopmentModuleDefinition>> listModules() async {
    final res = await request(HostMethods.moduleList);
    final items = (res['modules'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(DevelopmentModuleDefinition.fromJson).toList();
  }

  Future<List<TargetDeviceInfo>> listFlutterDevices() async {
    final res = await request(HostMethods.flutterDevices);
    final items = (res['devices'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(TargetDeviceInfo.fromJson).toList();
  }

  Future<List<RunnerConfig>> listRunners(String projectId) async {
    final res = await request(HostMethods.runnerList, {'projectId': projectId});
    final items = (res['runners'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(RunnerConfig.fromJson).toList();
  }

  Future<RunnerConfig> saveRunner(RunnerConfig runner) async {
    final res = await request(HostMethods.runnerSave, {
      'runner': runner.toJson(),
    });
    return RunnerConfig.fromJson(
      (res['runner'] as Map).cast<String, Object?>(),
    );
  }

  Future<void> startRunner(RunnerConfig runner) async {
    await request(HostMethods.runnerStart, {'runner': runner.toJson()});
  }

  Future<void> stopRunner(String runnerId) async {
    await request(HostMethods.runnerStop, {'runnerId': runnerId});
  }

  Future<void> executeRunnerAction(String runnerId, String action) async {
    await request(HostMethods.runnerExecuteAction, {
      'runnerId': runnerId,
      'action': action,
    });
  }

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

  Future<({PairingOffer offer, String offerUri})> createPairingOffer() async {
    final res = await request(HostMethods.pairingCreateOffer);
    return (
      offer: PairingOffer.fromJson(
        (res['offer'] as Map).cast<String, Object?>(),
      ),
      offerUri: res['offerUri'] as String? ?? '',
    );
  }

  Future<PairedDevice> pairDevice({
    required String deviceName,
    required String publicKeyB64,
  }) async {
    final res = await request(HostMethods.pairingPairDevice, {
      'deviceName': deviceName,
      'publicKeyB64': publicKeyB64,
    });
    return PairedDevice.fromJson(
      (res['device'] as Map).cast<String, Object?>(),
    );
  }

  Future<List<PairedDevice>> listPairedDevices() async {
    final res = await request(HostMethods.pairingListDevices);
    final items = (res['devices'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(PairedDevice.fromJson).toList();
  }

  Future<void> revokePairedDevice(String id) =>
      request(HostMethods.pairingRevokeDevice, {'id': id});

  Future<void> respondToPermission(String requestId, bool approved) => request(
    HostMethods.permissionRespond,
    {'requestId': requestId, 'approved': approved},
  );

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

  Future<void> disconnect() async {
    await _sub?.cancel();
    _sub = null;
    await _channel?.sink.close();
    _channel = null;
  }

  Future<void> dispose() async {
    await disconnect();
    await _eventsController.close();
  }
}
