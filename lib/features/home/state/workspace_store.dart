import 'dart:async';

import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/home/state/chat_default.dart';
import 'package:codefusion/features/home/state/chat_entry.dart';
import 'package:codefusion/features/home/state/conversation_drafts.dart';
import 'package:codefusion/features/home/state/conversation_error.dart';
import 'package:codefusion/features/home/state/danger_projects.dart';
import 'package:codefusion/features/home/state/files_view_state.dart';
import 'package:codefusion/features/home/state/git_comparison_mode.dart';
import 'package:codefusion/features/home/state/host_reconnector.dart';
import 'package:codefusion/features/home/state/last_project.dart';
import 'package:codefusion/features/home/state/pending_permission.dart';
import 'package:codefusion/features/home/state/project_dir_watcher.dart';
import 'package:codefusion/features/home/state/project_tab.dart';
import 'package:codefusion/features/home/state/queued_message.dart';
import 'package:codefusion/features/home/state/review_comment.dart';
import 'package:codefusion/features/home/state/runner_start_tracker.dart';
import 'package:codefusion/features/home/state/tab_selections.dart';
import 'package:codefusion/features/home/state/usage_tracker.dart';
import 'package:codefusion/features/home/state/viewed_conversations.dart';
import 'package:codefusion/features/home/state/workspace_agent_events.dart';
import 'package:codefusion/features/home/state/workspace_conversation_actions.dart';
import 'package:codefusion/features/home/state/workspace_git_actions.dart';
import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_permission_events.dart';
import 'package:codefusion/features/home/state/workspace_runner_actions.dart';
import 'package:codefusion/features/home/state/workspace_sync_events.dart';
import 'package:codefusion/features/home/state/workspace_transcript_cache.dart';
import 'package:codefusion/features/terminals/terminal_store.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:codefusion/services/notification_service.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart' show SystemSound, SystemSoundType;
import 'package:host_client/host_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signals/signals_flutter.dart';

export 'chat_default.dart';
export 'chat_entry.dart';
export 'conversation_error.dart';
export 'files_view_state.dart';
export 'git_comparison_mode.dart';
export 'pending_permission.dart';
export 'project_tab.dart';
export 'review_comment.dart';
export 'tab_selections.dart';
export 'workspace_agent_events.dart';
export 'workspace_conversation_actions.dart';
export 'workspace_git_actions.dart';
export 'workspace_pairing_actions.dart';
export 'workspace_permission_events.dart';
export 'workspace_project_actions.dart';
export 'workspace_runner_actions.dart';
export 'workspace_transcript_cache.dart';

class WorkspaceStore {
  WorkspaceStore(this.client, {this.notifications});

  final HostClient client;
  final NotificationService? notifications;
  StreamSubscription<HostEnvelope>? _eventSub;
  late final _dirWatcher = ProjectDirWatcher(
    onChange: ({required gitChanged}) =>
        unawaited(refreshChangedFiles(forceBaseline: gitChanged)),
    onTreeChange: () => fileTreeRevision.value++,
  );

  late final _reconnector = HostReconnector(
    client: client,
    onLost: () {
      isConnected.value = false;
      connectionError.value = 'The connection to the Host was lost.';
    },
    onRestored: _afterReconnect,
    onAttempting: (attempting) => isConnecting.value = attempting,
    onFailed: (e) => connectionError.value = e.toString(),
  );

  final isConnected = signal<bool>(false);
  final connectionError = signal<String?>(null);

  /// A connect or reconnect attempt is running.
  final isConnecting = signal<bool>(false);

  /// None of the saved addresses answered, so the app is looking up where
  /// the Host's tunnel moved to (see `TunnelRediscovery`).
  final isRediscovering = signal<bool>(false);

  /// The address the client connects to; changes when pairing or unpairing.
  late final hostUri = signal<Uri>(client.uri);

  /// An access token is saved (set by pairing, cleared by unpairing).
  late final hasAccessToken = signal<bool>(client.accessToken != null);
  final projects = signal<List<Project>>([]);
  final selectedProjectId = signal<String?>(null);
  final projectSearchQuery = signal<String>('');

  final conversationsByProject = signal<Map<String, List<Conversation>>>({});
  final selectedConversationId = signal<String?>(null);

  /// Bumped only when the user opens or creates a conversation, never on
  /// automatic reselection (startup, project switch); the phone layout
  /// follows it to the Chat tab.
  final conversationOpenRequests = signal<int>(0);
  final showArchivedConversations = signal<bool>(false);
  final providerFilter = signal<ProviderKind?>(null);

  /// Transcripts in memory; bounded by [WorkspaceTranscriptCache].
  final messagesByConversation = signal<Map<String, List<ChatEntry>>>({});
  final viewedConversations = ViewedConversations();
  final drafts = ConversationDrafts();

  /// Messages waiting for the running turn, sent in order after it.
  final queuedMessagesByConversation = signal<Map<String, List<QueuedMessage>>>(
    {},
  );

  /// Conversations whose next queued message is on its way to the Host.
  final sendingQueued = <String>{};

  /// Projects have loaded at least once on some connection.
  bool _loadedOnce = false;
  final errorsByConversation = signal<Map<String, List<ConversationError>>>({});
  final promptedAuthErrorIds = <String>{};
  final pendingPermissions = signal<List<PendingPermission>>([]);
  late final dangerProjects = DangerProjects(client);
  final isDarkTheme = signal<bool>(true);

  /// Whether a beep tells the user the agent is totally finished.
  final beepWhenDone = signal<bool>(true);

  /// Plays the beep. Replaced in tests.
  void Function() playDoneSound = () =>
      unawaited(SystemSound.play(SystemSoundType.alert));

  static const _beepPreference = 'beepWhenDone';

  /// The provider, model and effort every new chat starts on. Null keeps
  /// the old behavior: the current chat's provider and its default model.
  final defaultChat = signal<ChatDefault?>(null);

  static const _defaultChatPreference = 'defaultChat';

  /// Reads the saved settings. A missing store (tests) keeps the defaults.
  Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      beepWhenDone.value = prefs.getBool(_beepPreference) ?? true;
      defaultChat.value = ChatDefault.decode(
        prefs.getString(_defaultChatPreference),
      );
    } catch (_) {}
  }

  Future<void> setDefaultChat(ChatDefault? pick) async {
    defaultChat.value = pick;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (pick == null) {
        await prefs.remove(_defaultChatPreference);
      } else {
        await prefs.setString(_defaultChatPreference, pick.encode());
      }
    } catch (_) {}
  }

  Future<void> setBeepWhenDone(bool enabled) async {
    beepWhenDone.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_beepPreference, enabled);
    } catch (_) {}
  }

  /// The change list always shows uncommitted work (working tree and index
  /// vs HEAD); there is no picker for other comparisons.
  final comparisonMode = signal<GitComparisonMode>(
    GitComparisonMode.uncommitted,
  );
  final activeBaseline = signal<GitBaseline?>(null);
  final changedFiles = signal<List<GitChangedFile>>([]);
  final turnFileFilter = signal<Set<String>?>(null);
  final turnChangedFilesByConversation =
      signal<Map<String, List<GitChangedFile>>>({});
  final selectedChangedFilePath = signal<String?>(null);
  final hunksByFile = signal<Map<String, List<DiffHunk>>>({});

  /// Bumped each time a refresh reloads the open file's diff, so views that
  /// fetch their own content (the image diff) load it again.
  final diffRevision = signal<int>(0);

  /// Bumped when files may have been added or removed in the project (the
  /// folder watcher saw a change, or a turn finished), so the Files panel
  /// lists its open folders again.
  final fileTreeRevision = signal<int>(0);

  final _filesViews = <String, FilesViewState>{};

  /// The Files panel's open file and expanded folders for [rootPath].
  FilesViewState filesViewFor(String rootPath) =>
      _filesViews.putIfAbsent(rootPath, FilesViewState.new);

  /// A file the Files panel should open, at a line when given. The panel
  /// takes it, now or when it is next shown.
  final fileToShow = signal<({String path, int? line})?>(null);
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

  /// The runner whose output the Runner Output panel shows. Follows the
  /// most recently started runner; the panel's picker can change it.
  final logRunnerId = signal<String?>(null);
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

  /// Which tab of the Projects panel is showing: projects being worked on,
  /// or ones set aside for later.
  final projectTab = signal<ProjectTab>(ProjectTab.active);
  final tabSelections = TabSelections();

  /// Projects matching the search, on both tabs.
  late final searchedProjects = computed<List<Project>>(() {
    final q = projectSearchQuery.value.trim().toLowerCase();
    final showArchived = showArchivedConversations.value;
    return projects.value.where((p) {
      if (!showArchived && p.isArchived) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.rootPath.toLowerCase().contains(q);
    }).toList();
  });

  /// The searched projects on the tab showing.
  late final filteredProjects = computed<List<Project>>(() {
    final later = projectTab.value == ProjectTab.later;
    return [
      for (final p in searchedProjects.value)
        if (p.isLater == later) p,
    ];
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
    final showArchived = showArchivedConversations.value;
    final prov = providerFilter.value;
    return list.where((c) {
      if (prov != null && c.provider != prov) return false;
      return showArchived || !c.isArchived;
    }).toList();
  }

  /// Archived chats in [projectId] that the provider filter would show,
  /// so the panel always offers a way to show or hide them.
  int archivedConversationCount(String projectId) {
    final list =
        conversationsByProject.value[projectId] ?? const <Conversation>[];
    final prov = providerFilter.value;
    return list
        .where((c) => c.isArchived && (prov == null || c.provider == prov))
        .length;
  }

  Future<void> connect() async {
    unawaited(loadPreferences());
    hostUri.value = client.uri;
    isConnecting.value = true;
    try {
      connectionError.value = null;
      await client.connect();
      isConnected.value = true;
      _listenToHost();
      unawaited(notifications?.requestPermission());
    } catch (e) {
      isConnected.value = false;
      connectionError.value = e.toString();
      return;
    } finally {
      isConnecting.value = false;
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
    unawaited(loadPreferences());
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
    await syncPendingPermissions();
    drainIdleQueues(); // Typed while offline, or before a manual connect.
  }

  /// Tries to reconnect right away if the connection dropped, e.g. when the
  /// app returns to the foreground or the network changes. [aliveTimeout]
  /// bounds the check of a socket that still looks connected. An unpaired
  /// phone still tries: with `adb reverse` its own address reaches the Mac.
  Future<void> reconnectIfNeeded({
    Duration aliveTimeout = const Duration(seconds: 10),
  }) => _reconnector.reconnectNow(aliveTimeout: aliveTimeout);

  /// Stops scheduled retries (after unpairing).
  void stopReconnecting() => _reconnector.cancel();

  /// A phone still on the default this-device address with no token: it
  /// was never paired with a Mac (or was unpaired), so it shows the pairing
  /// screen rather than failing to connect in silence. A token on a
  /// this-device address (simulator, `adb reverse`) counts as paired.
  /// Always false on the desktop.
  late final needsPairing = computed(
    () =>
        PlatformInfo.isMobile &&
        !isConnected.value &&
        !hasAccessToken.value &&
        HostEndpointService.isLoopback(hostUri.value),
  );

  /// Paired with a Mac: a Mac's address, or a saved token.
  bool get isPaired =>
      !HostEndpointService.isLoopback(hostUri.value) || hasAccessToken.value;

  /// Back after a drop: reload the lists, since the events sent while the
  /// connection was down are gone (and a restarted Host has none of them).
  Future<void> _afterReconnect() async {
    isConnected.value = true;
    connectionError.value = null;
    _listenToHost();
    if (!_loadedOnce) {
      // The first connect failed, so nothing was ever loaded.
      return _initialLoad();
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
      final selectedProj = selectedProjectId.value;
      if (selectedProj != null) {
        unawaited(_loadProjectPanels(selectedProj));
      }
      unawaited(terminals.reattach().catchError((Object _) {}));
    } catch (e) {
      connectionError.value = e.toString();
    }
    await syncPendingPermissions();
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
      handlePermissionRequested(env.payload);
    } else if (!terminals.applyEvent(env)) {
      applyRunnerEvent(env);
    }
  }

  /// The project to open when none is chosen: the top of the Active tab.
  /// Projects set aside for later or archived are opened only when there
  /// is nothing else.
  static Project? firstActiveProject(List<Project> list) {
    for (final p in list) {
      if (!p.isLater && !p.isArchived) return p;
    }
    for (final p in list) {
      if (!p.isArchived) return p;
    }
    return list.isEmpty ? null : list.first;
  }

  Future<void> refreshProjects() async {
    final list = await client.listProjects();
    projects.value = list;
    if (selectedProjectId.value == null) {
      // The project worked on last, else the top of the Active tab.
      final open = LastProject.pick(
        list,
        await LastProject.load(),
        firstActiveProject,
      );
      if (open != null && selectedProjectId.value == null) {
        // Show it in the projects list too.
        projectTab.value = open.isLater ? ProjectTab.later : ProjectTab.active;
        await selectProject(open.id);
      }
    }
    await loadExpandedConversations();
  }

  /// Loads the chats of every expanded project whose chats are not loaded
  /// yet. Only the selected project's chats used to load, so after a
  /// restart every other project in the list looked empty.
  Future<void> loadExpandedConversations() async {
    if (!client.isConnected) return;
    final missing = [
      for (final p in projects.value)
        if (!p.isCollapsed && !conversationsByProject.value.containsKey(p.id))
          p.id,
    ];
    if (missing.isEmpty) return;
    final loaded = await Future.wait(
      missing.map((id) async {
        try {
          return (id, await client.listConversations(id));
        } catch (_) {
          // One unreadable project must not keep the others from showing.
          return (id, null);
        }
      }),
    );
    conversationsByProject.value = {
      ...conversationsByProject.value,
      for (final (id, convs) in loaded)
        // Chats loaded meanwhile (by selecting the project) are newer.
        if (convs != null && !conversationsByProject.value.containsKey(id))
          id: convs,
    };
  }

  Future<void> addProject(String rootPath, {String? name}) async {
    final proj = await client.addProject(rootPath, name: name);
    // The Host's "project added" event can arrive before this reply and add
    // the project already; adding by id keeps it from being listed twice.
    upsertProject(proj);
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
      final nextId = firstActiveProject(projects.value)?.id;
      selectedProjectId.value = nextId;
      if (nextId != null && client.isConnected) {
        unawaited(_loadProjectPanels(nextId));
      }
    }
  }

  /// Shows [conversationId] in [projectId], or its first conversation, as
  /// soon as the conversation list arrives. Runners, memory and the git scan load in the background, so a
  /// slow repository never holds up the AI conversation.
  Future<void> selectProject(String projectId, {String? conversationId}) async {
    selectedProjectId.value = projectId;
    unawaited(LastProject.save(projectId));
    _resetChangeView();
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
      final wanted = list.any((c) => c.id == conversationId);
      await selectConversation(wanted ? conversationId! : list.first.id);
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
    if (projectId == null) return;
    if (projectId == selectedProjectId.value) {
      if (client.isConnected &&
          !runnersByProject.value.containsKey(projectId)) {
        unawaited(_loadProjectPanels(projectId));
      }
      return;
    }
    selectedProjectId.value = projectId;
    unawaited(LastProject.save(projectId));
    _resetChangeView();
    if (client.isConnected) unawaited(_loadProjectPanels(projectId));
  }

  /// Clears Review Changes for another project. The previous project's
  /// "Turn files" filter and folded folders used to carry over, hiding
  /// files of the new one: a filter of the old turn's paths, and folders
  /// with the same name (`lib`, `test`, `android`) left folded.
  void _resetChangeView() {
    activeBaseline.value = null;
    changedFiles.value = const [];
    turnFileFilter.value = null;
    collapsedChangedDirs.value = {};
    collapsedStagedDirs.value = {};
    selectedChangedFilePath.value = null;
    stagedFilePaths.value = {};
    partiallyStagedPaths.value = {};
  }

  /// Loads the panels beside the conversation. Results for a project the user
  /// has already left are dropped.
  Future<void> _loadProjectPanels(String projectId) async {
    bool stale() => selectedProjectId.value != projectId;
    await Future.wait([
      () async {
        try {
          final runners = await client.listRunners(projectId);
          if (stale()) return;
          runnersByProject.value = {
            ...runnersByProject.value,
            projectId: runners,
          };
          unawaited(refreshRunnerStatuses().catchError((Object _) {}));
        } catch (_) {}
      }(),
      () async {
        try {
          final memory = await client.listMemory(projectId: projectId);
          if (stale()) return;
          memoryEntries.value = memory;
        } catch (_) {}
      }(),
      () async {
        try {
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
      }(),
    ]);
  }

  /// The user picked [conversationId]: select it and show it.
  Future<void> openConversation(String conversationId) {
    conversationOpenRequests.value++;
    return selectConversation(conversationId);
  }

  Future<void> selectConversation(String conversationId) async {
    selectedConversationId.value = conversationId;
    _followProjectOf(conversationId);
    noteConversationViewed(conversationId);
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

  /// Starts a chat on the default model from Settings when one is set;
  /// otherwise on [provider] with its own default model.
  Future<Conversation> createConversation({
    required String projectId,
    required String title,
    ProviderKind provider = ProviderKind.claudeCode,
  }) async {
    final pick = defaultChat.value;
    final useProvider = pick?.provider ?? provider;
    final now = DateTime.now().toUtc();
    var conv = client.isConnected
        ? await client.createConversation(
            projectId: projectId,
            title: title,
            provider: useProvider,
            model: pick?.model,
            effort: pick?.effort,
          )
        : Conversation(
            id: 'conv-${now.microsecondsSinceEpoch}',
            projectId: projectId,
            title: title,
            provider: useProvider,
            model: pick?.model,
            effort: pick?.effort,
            createdAt: now,
            updatedAt: now,
          );
    // A Host from before default models ignores them; set them after.
    if (pick != null &&
        (conv.model != pick.model || conv.effort != pick.effort)) {
      final wanted = conv.copyWith(model: pick.model, effort: pick.effort);
      try {
        conv = await client.updateConversation(wanted);
      } catch (_) {
        // The chat exists; it keeps the provider's own default model.
      }
    }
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
