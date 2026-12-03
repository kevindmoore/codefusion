import 'dart:async';
import 'dart:io';

import 'package:codefusion/features/home/state/chat_entry.dart';
import 'package:codefusion/features/home/state/conversation_error.dart';
import 'package:codefusion/features/home/state/git_comparison_mode.dart';
import 'package:codefusion/features/home/state/pending_permission.dart';
import 'package:codefusion/features/home/state/review_comment.dart';
import 'package:codefusion/features/home/state/workspace_agent_events.dart';
import 'package:codefusion/features/home/state/workspace_sync_events.dart';
import 'package:codefusion/features/home/state/workspace_git_actions.dart';
import 'package:codefusion/features/home/state/workspace_runner_actions.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:signals/signals_flutter.dart';

export 'chat_entry.dart';
export 'conversation_error.dart';
export 'git_comparison_mode.dart';
export 'pending_permission.dart';
export 'review_comment.dart';
export 'workspace_git_actions.dart';
export 'workspace_runner_actions.dart';

class WorkspaceStore {
  WorkspaceStore(this.client);

  final HostClient client;
  StreamSubscription<HostEnvelope>? _eventSub;
  StreamSubscription<FileSystemEvent>? _fsWatchSub;
  Timer? _fsDebounce;

  final isConnected = signal<bool>(false);
  final connectionError = signal<String?>(null);
  final projects = signal<List<Project>>([]);
  final selectedProjectId = signal<String?>(null);
  final projectSearchQuery = signal<String>('');

  final conversationsByProject = signal<Map<String, List<Conversation>>>({});
  final selectedConversationId = signal<String?>(null);

  /// Bumped only when the user opens or creates a conversation, never on
  /// automatic reselection (startup, project switch); the phone layout
  /// follows it to the Chat tab.
  final conversationOpenRequests = signal<int>(0);
  final showHiddenConversations = signal<bool>(false);
  final showArchivedConversations = signal<bool>(false);
  final providerFilter = signal<ProviderKind?>(null);

  final messagesByConversation = signal<Map<String, List<ChatEntry>>>({});
  final errorsByConversation = signal<Map<String, List<ConversationError>>>({});
  final pendingPermissions = signal<List<PendingPermission>>([]);
  final autoApproveConversations = signal<Set<String>>({});
  final isDarkTheme = signal<bool>(true);

  final comparisonMode = signal<GitComparisonMode>(
    GitComparisonMode.allAssignment,
  );
  final activeBaseline = signal<GitBaseline?>(null);
  final changedFiles = signal<List<GitChangedFile>>([]);
  final turnFileFilter = signal<Set<String>?>(null);
  final turnChangedFilesByConversation =
      signal<Map<String, List<GitChangedFile>>>({});
  final selectedChangedFilePath = signal<String?>(null);
  final hunksByFile = signal<Map<String, List<DiffHunk>>>({});
  final reviewedFilePaths = signal<Set<String>>({});
  final stagedFilePaths = signal<Set<String>>({});
  final changedFilesTreeMode = signal<bool>(true);
  final collapsedChangedDirs = signal<Set<String>>({});
  final collapsedStagedDirs = signal<Set<String>>({});
  final commitDraftMessage = signal<String>('');
  final reviewCommentsByFile = signal<Map<String, List<ReviewComment>>>({});

  final modules = signal<List<DevelopmentModuleDefinition>>([]);
  final flutterDevices = signal<List<TargetDeviceInfo>>([]);
  final runnersByProject = signal<Map<String, List<RunnerConfig>>>({});
  final runnerStatuses = signal<Map<String, ProcessStatus>>({});
  final runnerLogs = signal<List<ProcessLogEvent>>([]);

  final memoryEntries = signal<List<MemoryEntry>>([]);
  final intelligenceStatus = signal<IntelligenceStatus?>(null);
  final modelsByProvider =
      signal<
        Map<
          ProviderKind,
          List<({String id, String label, List<String> levels})>
        >
      >({});

  late final filteredProjects = computed<List<Project>>(() {
    final q = projectSearchQuery.value.trim().toLowerCase();
    final showArchived = showArchivedConversations.value;
    return projects.value.where((p) {
      if (!showArchived && p.isArchived) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.rootPath.toLowerCase().contains(q);
    }).toList();
  });

  late final selectedProject = computed<Project?>(() {
    final id = selectedProjectId.value;
    if (id == null) return null;
    for (final p in projects.value) {
      if (p.id == id) return p;
    }
    return null;
  });

  late final selectedConversation = computed<Conversation?>(() {
    final cid = selectedConversationId.value;
    final pid = selectedProjectId.value;
    if (cid == null || pid == null) return null;
    final list = conversationsByProject.value[pid] ?? const <Conversation>[];
    for (final c in list) {
      if (c.id == cid) return c;
    }
    return null;
  });

  List<Conversation> visibleConversationsFor(String projectId) {
    final list =
        conversationsByProject.value[projectId] ?? const <Conversation>[];
    final showHidden = showHiddenConversations.value;
    final showArchived = showArchivedConversations.value;
    final prov = providerFilter.value;
    return list.where((c) {
      if (!showHidden && c.isHidden) return false;
      if (!showArchived && c.isArchived) return false;
      if (prov != null && c.provider != prov) return false;
      return true;
    }).toList();
  }

  Future<void> connect() async {
    try {
      connectionError.value = null;
      await client.connect();
      isConnected.value = true;
      await _eventSub?.cancel();
      _eventSub = client.events.listen(_onHostEvent);
    } catch (e) {
      isConnected.value = false;
      connectionError.value = e.toString();
      return;
    }

    try {
      await Future.wait([refreshProjects(), _loadInitialHostMetadata()]);
    } catch (e) {
      connectionError.value = e.toString();
    }
  }

  Future<void> _loadInitialHostMetadata() async {
    modules.value = await client.listModules();
    intelligenceStatus.value = await client.getIntelligenceStatus();
    memoryEntries.value = await client.listMemory(
      projectId: selectedProjectId.value,
    );
    unawaited(refreshFlutterDevices());
    await refreshModelsFor(
      selectedConversation.value?.provider ?? ProviderKind.claudeCode,
    );
  }

  Future<void> refreshModelsFor(ProviderKind provider) async {
    if (!client.isConnected) return;
    final discovered = await client.listProviderModels(provider);
    if (discovered.isNotEmpty) {
      modelsByProvider.value = {
        ...modelsByProvider.value,
        provider: discovered,
      };
    }
  }

  void _onHostEvent(HostEnvelope env) {
    if (applySyncEvent(env)) return;
    if (env.method == HostMethods.eventAgentDelta) {
      handleAgentDelta(env.payload);
    } else if (env.method == HostMethods.eventAgentError) {
      handleAgentError(env.payload);
    } else if (env.method == HostMethods.eventPermissionRequested) {
      final reqId = env.payload['requestId'] as String;
      final cid = env.payload['conversationId'] as String;
      if (autoApproveConversations.value.contains(cid)) {
        if (client.isConnected) {
          unawaited(client.respondToPermission(reqId, true));
        }
        return;
      }
      pendingPermissions.value = [
        ...pendingPermissions.value,
        PendingPermission(
          requestId: reqId,
          conversationId: cid,
          toolName: env.payload['toolName'] as String? ?? 'Tool',
          description: env.payload['description'] as String? ?? '',
        ),
      ];
    } else if (env.method == HostMethods.eventRunnerLog) {
      final log = ProcessLogEvent.fromJson(env.payload);
      runnerLogs.value = [...runnerLogs.value, log];
    } else if (env.method == HostMethods.eventRunnerStatus) {
      final runnerId = env.payload['runnerId'] as String?;
      final statusName = env.payload['status'] as String?;
      if (runnerId != null && statusName != null) {
        runnerStatuses.value = {
          ...runnerStatuses.value,
          runnerId: ProcessStatus.values.byName(statusName),
        };
      }
    }
  }

  Future<void> refreshProjects() async {
    final list = await client.listProjects();
    projects.value = list;
    if (selectedProjectId.value == null && list.isNotEmpty) {
      await selectProject(list.first.id);
    }
  }

  Future<void> addProject(String rootPath, {String? name}) async {
    final proj = await client.addProject(rootPath, name: name);
    projects.value = [...projects.value, proj];
    await selectProject(proj.id);
  }

  Future<void> updateProject(Project project) async {
    final updated = client.isConnected
        ? await client.updateProject(project)
        : project;
    projects.value = [
      for (final p in projects.value)
        if (p.id == updated.id) updated else p,
    ];
  }

  Future<void> deleteProject(String projectId) async {
    if (client.isConnected) {
      await client.removeProject(projectId);
    }
    removeProjectLocal(projectId);
  }

  void removeProjectLocal(String projectId) {
    projects.value = projects.value.where((p) => p.id != projectId).toList();
    if (selectedProjectId.value == projectId) {
      selectedProjectId.value = projects.value.isNotEmpty
          ? projects.value.first.id
          : null;
    }
  }

  Future<void> selectProject(String projectId) async {
    selectedProjectId.value = projectId;
    if (client.isConnected) {
      final convs = await client.listConversations(projectId);
      conversationsByProject.value = {
        ...conversationsByProject.value,
        projectId: convs,
      };
      final runners = await client.listRunners(projectId);
      runnersByProject.value = {...runnersByProject.value, projectId: runners};
      memoryEntries.value = await client.listMemory(projectId: projectId);
      final proj = selectedProject.value;
      _watchProjectDir(proj?.rootPath);
      if (proj != null) {
        try {
          activeBaseline.value = await client.captureBaseline(
            assignmentId: 'proj-${proj.id}',
            repositoryDir: proj.rootPath,
            executionDir: proj.rootPath,
          );
          await refreshChangedFiles();
        } catch (_) {
          activeBaseline.value = null;
          changedFiles.value = const [];
        }
      }
    }
    final list = visibleConversationsFor(projectId);
    if (list.isNotEmpty) {
      await selectConversation(list.first.id);
    } else {
      selectedConversationId.value = null;
    }
  }

  /// The user picked [conversationId]: select it and show it.
  Future<void> openConversation(String conversationId) {
    conversationOpenRequests.value++;
    return selectConversation(conversationId);
  }

  Future<void> selectConversation(String conversationId) async {
    selectedConversationId.value = conversationId;
    if (!client.isConnected) return;
    final persisted = await client.listConversationMessages(conversationId);
    if (persisted.isNotEmpty) {
      messagesByConversation.value = {
        ...messagesByConversation.value,
        conversationId: [
          for (final m in persisted)
            ChatEntry(
              id: m.id,
              role: m.role,
              text: m.text,
              toolDetails: m.toolDetails,
            ),
        ],
      };
    }
  }

  void toggleProjectCollapsed(String projectId) {
    projects.value = [
      for (final p in projects.value)
        if (p.id == projectId) p.copyWith(isCollapsed: !p.isCollapsed) else p,
    ];
  }

  void toggleProjectFavorite(String projectId) {
    projects.value = [
      for (final p in projects.value)
        if (p.id == projectId) p.copyWith(isFavorite: !p.isFavorite) else p,
    ];
  }

  Future<Conversation> createConversation({
    required String projectId,
    required String title,
    ProviderKind provider = ProviderKind.claudeCode,
  }) async {
    final now = DateTime.now().toUtc();
    final conv = client.isConnected
        ? await client.createConversation(
            projectId: projectId,
            title: title,
            provider: provider,
          )
        : Conversation(
            id: 'conv-${now.microsecondsSinceEpoch}',
            projectId: projectId,
            title: title,
            provider: provider,
            createdAt: now,
            updatedAt: now,
          );
    upsertConversation(conv);
    selectedConversationId.value = conv.id;
    conversationOpenRequests.value++;
    return conv;
  }

  Future<void> updateConversation(Conversation updated) async {
    final saved = client.isConnected
        ? await client.updateConversation(updated)
        : updated;
    upsertConversation(saved);
  }

  Future<void> deleteConversation(
    String projectId,
    String conversationId,
  ) async {
    if (client.isConnected) {
      await client.deleteConversation(conversationId);
    }
    removeConversation(conversationId);
  }

  Future<void> sendMessage(String conversationId, String text) async {
    final current =
        messagesByConversation.value[conversationId] ?? const <ChatEntry>[];
    messagesByConversation.value = {
      ...messagesByConversation.value,
      conversationId: [
        ...current,
        ChatEntry(
          id: 'user-${DateTime.now().microsecondsSinceEpoch}',
          role: 'user',
          text: text,
        ),
      ],
    };
    if (client.isConnected) {
      var conv = selectedConversation.value;
      if (conv != null && conv.title == 'New Conversation') {
        final autoTitle = text.length > 42
            ? '${text.substring(0, 42)}...'
            : text;
        conv = conv.copyWith(title: autoTitle);
        await updateConversation(conv);
      }
      patchConversation(conversationId, status: ConversationStatus.working);
      final proj = selectedProject.value;
      await client.sendMessage(
        conversationId,
        text,
        executeProvider: true,
        provider: conv?.provider,
        workingDirectory: conv?.worktreePath ?? proj?.rootPath,
        nativeSessionId: conv?.nativeSessionId,
        model: conv?.model,
        effort: conv?.effort,
      );
    }
  }

  Future<void> respondToPermission(String requestId, bool approved) async {
    pendingPermissions.value = pendingPermissions.value
        .where((p) => p.requestId != requestId)
        .toList();
    if (client.isConnected) {
      await client.respondToPermission(requestId, approved);
    }
  }

  Future<void> setAutoApprove(String conversationId, bool enabled) async {
    final next = Set<String>.from(autoApproveConversations.value);
    if (enabled) {
      next.add(conversationId);
    } else {
      next.remove(conversationId);
    }
    autoApproveConversations.value = next;
    if (enabled) {
      final matching = pendingPermissions.value
          .where((p) => p.conversationId == conversationId)
          .toList();
      for (final perm in matching) {
        await respondToPermission(perm.requestId, true);
      }
    }
  }

  Future<void> switchProvider(
    Conversation conv,
    ProviderKind toProvider,
  ) async {
    if (conv.provider == toProvider) return;
    final entries =
        messagesByConversation.value[conv.id] ?? const <ChatEntry>[];
    final recent = entries.map((e) => '${e.role}: ${e.text}').toList();

    Conversation updated;
    if (client.isConnected) {
      final res = await client.switchProvider(
        conversation: conv,
        toProvider: toProvider,
        recentMessages: recent,
      );
      updated = res.conversation;
    } else {
      updated = conv.copyWith(
        provider: toProvider,
        nativeSessionId: null,
        updatedAt: DateTime.now().toUtc(),
      );
    }
    await updateConversation(updated);
    await refreshModelsFor(toProvider);
  }

  Future<void> cancelActiveTurn(Conversation conv) async {
    if (client.isConnected) {
      await client.cancelAgent(conv.id, conv.provider);
    }
    await updateConversation(conv.copyWith(status: ConversationStatus.idle));
  }

  void _watchProjectDir(String? rootPath) {
    _fsDebounce?.cancel();
    unawaited(_fsWatchSub?.cancel());
    _fsWatchSub = null;
    if (rootPath == null || !Directory(rootPath).existsSync()) return;
    _fsWatchSub = Directory(rootPath).watch(recursive: true).listen((event) {
      final path = event.path;
      if (path.contains('/.dart_tool/') ||
          path.contains('/build/') ||
          path.contains('/.git/objects/') ||
          path.contains('/.git/logs/')) {
        return;
      }
      _fsDebounce?.cancel();
      _fsDebounce = Timer(const Duration(milliseconds: 450), () {
        unawaited(refreshChangedFiles(forceBaseline: path.contains('/.git/')));
      });
    }, onError: (_) {});
  }

  void dispose() {
    _fsDebounce?.cancel();
    _fsWatchSub?.cancel();
    _eventSub?.cancel();
  }
}
