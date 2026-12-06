import 'dart:async';

import 'package:codefusion/features/home/state/chat_entry.dart';
import 'package:codefusion/features/home/state/conversation_error.dart';
import 'package:codefusion/features/home/state/git_comparison_mode.dart';
import 'package:codefusion/features/home/state/host_reconnector.dart';
import 'package:codefusion/features/home/state/pending_permission.dart';
import 'package:codefusion/features/home/state/project_dir_watcher.dart';
import 'package:codefusion/features/home/state/review_comment.dart';
import 'package:codefusion/features/home/state/runner_start_tracker.dart';
import 'package:codefusion/features/home/state/usage_tracker.dart';
import 'package:codefusion/features/home/state/workspace_agent_events.dart';
import 'package:codefusion/features/home/state/workspace_conversation_actions.dart';
import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_sync_events.dart';
import 'package:codefusion/features/home/state/workspace_git_actions.dart';
import 'package:codefusion/features/home/state/workspace_runner_actions.dart';
import 'package:codefusion/features/terminals/terminal_store.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:signals/signals_flutter.dart';

export 'chat_entry.dart';
export 'conversation_error.dart';
export 'git_comparison_mode.dart';
export 'pending_permission.dart';
export 'review_comment.dart';
export 'workspace_agent_events.dart';
export 'workspace_conversation_actions.dart';
export 'workspace_git_actions.dart';
export 'workspace_runner_actions.dart';

class WorkspaceStore {
  WorkspaceStore(this.client);

  final HostClient client;
  StreamSubscription<HostEnvelope>? _eventSub;
  late final _dirWatcher = ProjectDirWatcher(
    onChange: ({required gitChanged}) =>
        unawaited(refreshChangedFiles(forceBaseline: gitChanged)),
  );

  late final _reconnector = HostReconnector(
    client: client,
    onLost: () => isConnected.value = false,
    onRestored: _afterReconnect,
  );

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

  /// Messages waiting for the conversation's current turn to finish; each is
  /// sent in order once it does. See `WorkspaceMessageQueue`.
  final queuedMessagesByConversation = signal<Map<String, List<String>>>({});

  /// Conversations whose next queued message is on its way to the Host.
  final sendingQueued = <String>{};

  /// Projects have loaded at least once on some connection.
  bool _loadedOnce = false;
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

  /// Staged files that also have unstaged edits; they belong in both lists.
  final partiallyStagedPaths = signal<Set<String>>({});
  final changedFilesTreeMode = signal<bool>(true);
  final collapsedChangedDirs = signal<Set<String>>({});
  final collapsedStagedDirs = signal<Set<String>>({});
  final commitDraftMessage = signal<String>('');
  final reviewCommentsByFile = signal<Map<String, List<ReviewComment>>>({});

  final modules = signal<List<DevelopmentModuleDefinition>>([]);
  final flutterDevices = signal<List<TargetDeviceInfo>>([]);
  final runnersByProject = signal<Map<String, List<RunnerConfig>>>({});
  final runnerStatuses = signal<Map<String, ProcessStatus>>({});
  final runnerStart = RunnerStartTracker();
  final runnerLogs = signal<List<ProcessLogEvent>>([]);
  static const maxRunnerLogLines = 5000;

  late final terminals = TerminalStore(client);
  final usage = UsageTracker();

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
      _listenToHost();
    } catch (e) {
      isConnected.value = false;
      connectionError.value = e.toString();
      return;
    }
    await _initialLoad();
  }

  /// Takes Host events and watches for drops. Subscribes once, whichever
  /// connection succeeds first: [connect], or a reconnect after the first
  /// attempt failed (which used to leave the app without live updates).
  void _listenToHost() {
    _eventSub ??= client.events.listen(_onHostEvent);
    _reconnector.watch();
  }

  Future<void> _initialLoad() async {
    // An older Host without terminals simply has none to show.
    unawaited(terminals.reattach().catchError((Object _) {}));
    try {
      await Future.wait([
        refreshProjects().then((_) => _loadedOnce = true),
        _loadInitialHostMetadata(),
      ]);
    } catch (e) {
      connectionError.value = e.toString();
    }
  }

  /// Tries to reconnect right away if the connection dropped, e.g. when the
  /// app returns to the foreground.
  Future<void> reconnectIfNeeded() => _reconnector.reconnectNow();

  /// Back after a drop: reload the lists, since the events sent while the
  /// connection was down are gone (and a restarted Host has none of them).
  Future<void> _afterReconnect() async {
    isConnected.value = true;
    connectionError.value = null;
    _listenToHost();
    if (!_loadedOnce) {
      // The first connect failed, so nothing was ever loaded.
      await _initialLoad();
      drainIdleQueues();
      return;
    }
    try {
      projects.value = await client.listProjects();
      for (final projectId in conversationsByProject.value.keys.toList()) {
        final convs = await client.listConversations(projectId);
        conversationsByProject.value = {
          ...conversationsByProject.value,
          projectId: convs,
        };
      }
      final selected = selectedConversationId.value;
      if (selected != null) await selectConversation(selected);
      unawaited(terminals.reattach().catchError((Object _) {}));
    } catch (e) {
      connectionError.value = e.toString();
    }
    drainIdleQueues();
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
    } else if (env.method == HostMethods.eventAgentUsage) {
      usage.apply(env.payload);
    } else if (env.method == HostMethods.eventAgentError) {
      handleAgentError(env.payload);
    } else if (env.method == HostMethods.eventPermissionResolved) {
      final reqId = env.payload['requestId'] as String;
      pendingPermissions.value = pendingPermissions.value
          .where((p) => p.requestId != reqId)
          .toList();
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
        PendingPermission.fromPayload(env.payload),
      ];
    } else if (!terminals.applyEvent(env)) {
      applyRunnerEvent(env);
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

  /// Shows [projectId]'s first conversation as soon as the conversation list
  /// arrives. Runners, memory and the git scan load in the background, so a
  /// slow repository never holds up the AI conversation.
  Future<void> selectProject(String projectId) async {
    selectedProjectId.value = projectId;
    activeBaseline.value = null;
    changedFiles.value = const [];
    if (client.isConnected) {
      final convs = await client.listConversations(projectId);
      if (selectedProjectId.value != projectId) return;
      conversationsByProject.value = {
        ...conversationsByProject.value,
        projectId: convs,
      };
      unawaited(_loadProjectPanels(projectId));
    }
    final list = visibleConversationsFor(projectId);
    if (list.isNotEmpty) {
      await selectConversation(list.first.id);
    } else {
      selectedConversationId.value = null;
    }
  }

  /// Makes the project of [conversationId] the selected one when it is not.
  ///
  /// Opening a chat in another project from the project list (or creating
  /// one there) used to leave the old project selected. Everything keyed on
  /// the selected project then pointed at the wrong one: "New conversation"
  /// in the chat header created a chat in the previous project, and the
  /// changed files and runners were the previous project's.
  void _followProjectOf(String conversationId) {
    String? projectId;
    for (final entry in conversationsByProject.value.entries) {
      if (entry.value.any((c) => c.id == conversationId)) {
        projectId = entry.key;
        break;
      }
    }
    if (projectId == null || projectId == selectedProjectId.value) return;
    selectedProjectId.value = projectId;
    activeBaseline.value = null;
    changedFiles.value = const [];
    if (client.isConnected) unawaited(_loadProjectPanels(projectId));
  }

  /// Loads the panels beside the conversation. Results for a project the user
  /// has already left are dropped.
  Future<void> _loadProjectPanels(String projectId) async {
    bool stale() => selectedProjectId.value != projectId;
    try {
      final (runners, memory) = await (
        client.listRunners(projectId),
        client.listMemory(projectId: projectId),
      ).wait;
      if (stale()) return;
      runnersByProject.value = {...runnersByProject.value, projectId: runners};
      memoryEntries.value = memory;
      unawaited(refreshRunnerStatuses().catchError((_) {}));
      final proj = selectedProject.value;
      _dirWatcher.watch(proj?.rootPath);
      if (proj == null) return;
      final baseline = await client.captureBaseline(
        assignmentId: 'proj-${proj.id}',
        repositoryDir: proj.rootPath,
        executionDir: proj.rootPath,
      );
      if (stale()) return;
      activeBaseline.value = baseline;
      await refreshChangedFiles();
    } catch (_) {
      if (stale()) return;
      activeBaseline.value = null;
      changedFiles.value = const [];
    }
  }

  /// The user picked [conversationId]: select it and show it.
  Future<void> openConversation(String conversationId) {
    conversationOpenRequests.value++;
    return selectConversation(conversationId);
  }

  Future<void> selectConversation(String conversationId) async {
    selectedConversationId.value = conversationId;
    _followProjectOf(conversationId);
    if (!client.isConnected) return;
    final history = await client.conversationHistory(conversationId);
    final persisted = history.messages;
    // The Host remembers the last turn's files across restarts. Anything the
    // app already learned live is newer, so it wins.
    final keptFiles = history.turnFiles;
    if (keptFiles != null &&
        !turnChangedFilesByConversation.value.containsKey(conversationId)) {
      turnChangedFilesByConversation.value = {
        ...turnChangedFilesByConversation.value,
        conversationId: keptFiles,
      };
    }
    if (persisted.isNotEmpty) {
      final saved = [
        for (final m in persisted)
          ChatEntry(
            id: m.id,
            role: m.role,
            text: m.text,
            toolDetails: m.toolDetails,
          ),
      ];
      // A running turn's reply is not saved until it ends; keep it.
      final local = messagesByConversation.value[conversationId] ?? const [];
      messagesByConversation.value = {
        ...messagesByConversation.value,
        conversationId: isConversationBusy(conversationId)
            ? mergeLiveTranscript(local, saved)
            : saved,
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
    _followProjectOf(conv.id);
    conversationOpenRequests.value++;
    return conv;
  }

  void dispose() {
    runnerStart.dispose();
    _dirWatcher.stop();
    _eventSub?.cancel();
    _reconnector.dispose();
  }
}
