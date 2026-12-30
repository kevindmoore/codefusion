import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/files/line_joined_selection.dart';
import 'package:codefusion/features/conversation/attachment_resolver.dart';
import 'package:codefusion/features/conversation/chat_display_items.dart';
import 'package:codefusion/features/conversation/conversation_alerts_panel.dart';
import 'package:codefusion/features/conversation/conversation_composer.dart';
import 'package:codefusion/features/conversation/conversation_empty_state.dart';
import 'package:codefusion/features/conversation/conversation_model_picker.dart';
import 'package:codefusion/features/conversation/conversation_scroll_buttons.dart';
import 'package:codefusion/features/conversation/conversation_usage_panel.dart';
import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:codefusion/features/conversation/provider_auth_prompt_dialog.dart';
import 'package:codefusion/features/conversation/read_group_tile.dart';
import 'package:codefusion/features/conversation/thinking_indicator.dart';
import 'package:codefusion/features/conversation/tool_run_tile.dart';
import 'package:codefusion/features/conversation/transcript_grouper.dart';
import 'package:codefusion/features/conversation/turn_changed_files_card.dart';
import 'package:codefusion/features/conversation/turn_edited_files.dart';
import 'package:codefusion/features/conversation/turn_status_chip.dart';
import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class ConversationPanel extends StatefulWidget {
  const ConversationPanel({
    super.key,
    required this.store,
    required this.onReviewChanges,
    this.onOpenTerminal,
    this.onOpenFile,
    this.attachments,
    this.pickFiles,
  });

  final WorkspaceStore store;
  final VoidCallback onReviewChanges;

  /// Brings the Terminal panel forward after a command is typed into it.
  final VoidCallback? onOpenTerminal;

  /// Shows a file named in a message, at a line when it has one.
  final void Function(String path, int? line)? onOpenFile;

  /// Overrides for tests; by default phones upload through the Host client
  /// and files come from the platform file picker.
  final AttachmentResolver? attachments;
  final Future<List<XFile>> Function()? pickFiles;

  /// Below this screen width (phones) the header and composer compact.
  static const compactWidth = 760.0;

  /// Below this panel width the header's buttons drop their labels.
  static const iconOnlyBelow = 520.0;

  @override
  State<ConversationPanel> createState() => _ConversationPanelState();
}

class _ConversationPanelState extends State<ConversationPanel> {
  final _scrollController = ScrollController();
  final _grouper = TranscriptGrouper();

  /// Each conversation keeps its own controller while this panel is mounted,
  /// backed by [WorkspaceStore.drafts] so unsent text survives panel unmounts.
  final _drafts = <String, TextEditingController>{};
  String _lastStructure = '';
  String _lastContent = '';

  /// How close to the newest message still counts as "at the bottom".
  static const _nearBottom = 80.0;

  TextEditingController _draft(String cid) => _drafts.putIfAbsent(cid, () {
    final controller = TextEditingController(
      text: widget.store.drafts.textFor(cid),
    );
    controller.addListener(
      () => widget.store.drafts.setText(cid, controller.text),
    );
    return controller;
  });

  /// Uploads in progress; sending waits until they finish so a message
  /// never goes out without the file it was meant to carry.
  int _uploading = 0;
  bool _authPromptOpen = false;

  late final AttachmentResolver _attachments =
      widget.attachments ??
      AttachmentResolver(
        upload: _uploadAttachment,
        hostUri: () =>
            widget.store.client.connectedUri ?? widget.store.client.uri,
      );

  /// Uploads a picked file, waiting for the Host connection to recover if
  /// opening the mobile file picker backgrounded the app and dropped the
  /// socket.
  Future<String> _uploadAttachment({
    required String conversationId,
    required String fileName,
    required List<int> bytes,
  }) async {
    final store = widget.store;
    if (!store.client.isConnected) {
      await store.reconnectIfNeeded();
    }
    try {
      return await store.client.uploadAttachment(
        conversationId: conversationId,
        fileName: fileName,
        bytes: bytes,
      );
    } catch (_) {
      await store.reconnectIfNeeded();
      if (!store.client.isConnected) rethrow;
      return store.client.uploadAttachment(
        conversationId: conversationId,
        fileName: fileName,
        bytes: bytes,
      );
    }
  }

  Future<void> _runInTerminal(String command, {bool execute = false}) async {
    final projectId =
        widget.store.selectedConversation.value?.projectId ??
        widget.store.selectedProjectId.value;
    if (projectId == null) return;
    final ok = await widget.store.terminals.typeCommand(
      projectId,
      command,
      execute: execute,
    );
    if (!mounted) return;
    if (ok) {
      widget.onOpenTerminal?.call();
    } else {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Could not reach a Terminal.')),
      );
    }
  }

  void _maybePromptAuth(Conversation conv, List<ConversationError> errors) {
    if (_authPromptOpen) return;
    for (final err in errors.reversed) {
      final command = err.authLoginCommandFor(conv.provider);
      if (command == null) continue;
      if (!widget.store.promptedAuthErrorIds.add(err.id)) continue;
      _authPromptOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          if (!mounted) return;
          final signIn = await showProviderAuthPromptDialog(
            context,
            provider: conv.provider,
            command: command,
          );
          if (signIn && mounted) {
            await _runInTerminal(command, execute: true);
          }
        } finally {
          _authPromptOpen = false;
        }
      });
      return;
    }
  }

  /// Picks one or more files (⌘- or Shift-click in the picker) and attaches
  /// them all. They upload together; one that fails is reported and the
  /// rest are still attached, in the order they were picked.
  Future<void> _attachFiles() async {
    final conversationId = widget.store.selectedConversation.value?.id;
    final files = await (widget.pickFiles ?? openFiles)();
    if (files.isEmpty || conversationId == null || !mounted) return;
    setState(() => _uploading++);
    try {
      final results = await Future.wait([
        for (final file in files)
          _attachments
              .hostPath(file, conversationId: conversationId)
              .then<({String? path, Object? error})>(
                (path) => (path: path, error: null),
                onError: (Object e) => (path: null, error: e),
              ),
      ]);
      if (!mounted) return;
      // Goes to the chat it was picked in, even if another is open now.
      setState(() {
        for (final r in results) {
          final path = r.path;
          if (path != null) {
            widget.store.drafts.addAttachment(conversationId, path);
          }
        }
      });
      final failed = [
        for (var i = 0; i < files.length; i++)
          if (results[i].error != null)
            '${FileNames.of(files[i].name)}: ${results[i].error}',
      ];
      if (failed.isNotEmpty) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Could not attach ${failed.join('; ')}')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading--);
    }
  }

  /// Follows new content to the bottom. A new chat, message, prompt or card
  /// ([structure]) always scrolls; a reply growing token by token
  /// ([content]) only when the reader is already at the bottom, so reading
  /// further up isn't interrupted on every token.
  void _followNewContent({required String structure, required String content}) {
    final structural = structure != _lastStructure;
    if (!structural && content == _lastContent) return;
    _lastStructure = structure;
    _lastContent = content;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      // The list is reversed, so offset 0 is the newest message.
      if (structural || _scrollController.offset <= _nearBottom) {
        _jumpToNewest();
      }
    });
  }

  /// Jumps to the newest message. Rows built for the first time are only
  /// measured during that jump's layout, and the list may then correct its
  /// offset by a few pixels, so the jump is repeated once after it.
  void _jumpToNewest() {
    _scrollController.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      if (_scrollController.offset != 0) _scrollController.jumpTo(0);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    for (final c in _drafts.values) {
      c.dispose();
    }
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final conv = widget.store.selectedConversation.value;
        if (conv == null) {
          return ConversationEmptyState(
            hasProject: widget.store.selectedProjectId.value != null,
            onNewConversation: _newConversation,
          );
        }

        final entries =
            widget.store.messagesByConversation.value[conv.id] ??
            const <ChatEntry>[];
        final permissions = widget.store.pendingPermissions.value
            .where((p) => p.conversationId == conv.id)
            .toList();
        final hasQuestion = permissions.any((p) => p.isQuestion);
        final errors =
            widget.store.errorsByConversation.value[conv.id] ??
            const <ConversationError>[];
        _maybePromptAuth(conv, errors);
        // Null: unknown, e.g. the app restarted since the turn. Empty: the
        // last turn changed no files.
        // Without a record from the Host, rebuild it from the edits the
        // transcript shows, so Review still scopes to this turn.
        final knownTurnFiles =
            widget.store.turnChangedFilesByConversation.value[conv.id] ??
            turnFilesFromTranscript(
              entries: entries,
              changed: widget.store.changedFiles.value,
              projectRoot: widget.store.selectedProject.value?.rootPath,
            );
        // Each turn's list is part of the transcript. This one is drawn at
        // the end only when the Host saved none for the turn (an older Host).
        final listed = entries.reversed
            .takeWhile((e) => e.role != 'user')
            .any((e) => e.role == 'files');
        final turnFiles = listed
            ? const <GitChangedFile>[]
            : knownTurnFiles ?? const <GitChangedFile>[];
        final isAutoApprove = widget.store.dangerProjects.ids.value.contains(
          conv.projectId,
        );
        // Tool rows show while the agent is still adding them, then fold
        // into one line so a long turn doesn't bury the conversation.
        final items = _grouper.group(
          entries,
          working: busyConversationStatuses.contains(conv.status),
        );
        final hasFooter =
            conv.status == ConversationStatus.working || turnFiles.isNotEmpty;
        final lastLen = entries.isNotEmpty ? entries.last.text.length : 0;
        _followNewContent(
          structure:
              '${conv.id}:${entries.length}:${permissions.length}:${turnFiles.length}',
          content: '$lastLen:${conv.status.name}',
        );
        final draft = _draft(conv.id);
        final attached = widget.store.drafts.attachmentsFor(conv.id);

        final scheme = Theme.of(context).colorScheme;
        final screen = MediaQuery.sizeOf(context);
        final compact = screen.width < ConversationPanel.compactWidth;
        // Height left once the on-screen keyboard is up; extras between the
        // transcript and the composer may use at most a quarter of it.
        final usableHeight =
            screen.height - MediaQuery.viewInsetsOf(context).bottom;
        return Column(
          children: [
            LayoutBuilder(
              // A narrow panel (a split window) gets the phone's icon-only
              // buttons, but keeps the title the phone's top bar shows.
              builder: (context, box) {
                final iconOnly =
                    compact || box.maxWidth < ConversationPanel.iconOnlyBelow;
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: scheme.outlineVariant),
                    ),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // On a phone-width screen the top bar names the chat.
                      if (!compact)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: Text(
                            conv.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (conv.status != ConversationStatus.idle)
                            TurnStatusChip(status: conv.status),
                          FilterChip(
                            // No room for the icon on a phone; red says it.
                            avatar: iconOnly
                                ? null
                                : Icon(
                                    Icons.warning_amber_rounded,
                                    size: 16,
                                    color: isAutoApprove
                                        ? Theme.of(context).colorScheme.onError
                                        : Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                  ),
                            showCheckmark: false,
                            label: Text(
                              'Danger mode',
                              style: TextStyle(
                                fontSize: 12,
                                color: isAutoApprove
                                    ? Theme.of(context).colorScheme.onError
                                    : null,
                              ),
                            ),
                            tooltip:
                                'Approve every command in this project without '
                                'asking. rm -rf and questions still ask you; '
                                'protected commands are still refused.',
                            selected: isAutoApprove,
                            selectedColor: Theme.of(context).colorScheme.error,
                            visualDensity: VisualDensity.compact,
                            onSelected: (enabled) => widget.store.setDangerMode(
                              conv.projectId,
                              enabled,
                            ),
                          ),
                          if (iconOnly)
                            IconButton(
                              tooltip: 'Review Changes',
                              icon: const Icon(Icons.difference, size: 18),
                              onPressed: () => _review(knownTurnFiles),
                            )
                          else
                            FilledButton.tonalIcon(
                              onPressed: () => _review(knownTurnFiles),
                              icon: const Icon(Icons.difference, size: 16),
                              label: const Text('Review Changes'),
                            ),
                          IconButton(
                            tooltip: 'New Conversation',
                            icon: const Icon(
                              Icons.add_comment_outlined,
                              size: 18,
                            ),
                            onPressed: _newConversation,
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            // A waiting question needs the room for its choices and buttons.
            if (!hasQuestion)
              ConversationUsagePanel(
                store: widget.store,
                conversation: conv,
                // Open, it still leaves most of the screen to the chat, even
                // with the keyboard up.
                maxOpenHeight: usableHeight * (compact ? 0.25 : 0.35),
              ),
            Expanded(
              child: Stack(
                children: [
                  // One selection for the whole chat: a drag runs across
                  // paragraphs, lists, code and messages, and ⌘C or the
                  // right-click menu copies it.
                  SelectionArea(
                    // Reversed so the newest message sits at offset 0:
                    // opening a long chat lays out only what is on screen,
                    // instead of every message to reach the bottom.
                    child: ListView.builder(
                      controller: _scrollController,
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                      itemCount: items.length + (hasFooter ? 1 : 0),
                      itemBuilder: (context, index) {
                        final i = hasFooter
                            ? items.length - index
                            : items.length - 1 - index;
                        if (i == items.length) {
                          if (conv.status == ConversationStatus.working) {
                            return const ThinkingIndicator();
                          }
                          return TurnChangedFilesCard(
                            files: turnFiles,
                            onReviewAll: () => _review(turnFiles),
                            onReviewFile: (f) => _review(turnFiles, open: f),
                          );
                        }
                        if (items[i] case MessageItem(:final entry)
                            when entry.role == 'files') {
                          final files = entry.changedFiles;
                          return TurnChangedFilesCard(
                            key: ValueKey('files-${entry.id}'),
                            files: files,
                            onReviewAll: () => _review(files),
                            onReviewFile: (f) => _review(files, open: f),
                          );
                        }
                        // Copied text keeps each paragraph, list item and
                        // message on its own line.
                        final item = switch (items[i]) {
                          ReadGroupItem group => ReadGroupTile(
                            key: ValueKey('reads-${group.id}'),
                            group: group,
                          ),
                          ToolRunItem run => ToolRunTile(
                            key: ValueKey('tools-${run.id}'),
                            run: run,
                            onOpenFileLink: widget.onOpenFile,
                          ),
                          MessageItem(:final entry) => MessageBubble(
                            key: ValueKey('message-${entry.id}'),
                            entry: entry,
                            onRunCommand:
                                entry.role == 'user' || PlatformInfo.isMobile
                                ? null
                                : (command) => _runInTerminal(command),
                            onOpenFileLink: widget.onOpenFile,
                          ),
                        };
                        return LineJoinedSelection(
                          key: item.key,
                          breakAfter: true,
                          child: item,
                        );
                      },
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 8,
                    child: ConversationScrollButtons(
                      controller: _scrollController,
                      reversed: true,
                    ),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                // A question lists choices and its buttons; squeezed into
                // the usual strip they would scroll out of reach.
                maxHeight:
                    usableHeight *
                    (hasQuestion ? 0.7 : (compact ? 0.25 : 0.35)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConversationAlertsPanel(
                      permissions: permissions,
                      errors: errors,
                      maxHeight:
                          usableHeight *
                          (hasQuestion ? 0.65 : (compact ? 0.22 : 0.30)),
                      onDenyPermission: (perm) => widget.store
                          .respondToPermission(perm.requestId, false),
                      onAllowOncePermission: (perm) => widget.store
                          .respondToPermission(perm.requestId, true),
                      onAllowAlwaysPermission: (_) =>
                          widget.store.setDangerMode(conv.projectId, true),
                      onRememberPermission: (perm, allow, remember, rules) =>
                          widget.store.respondToPermission(
                            perm.requestId,
                            allow,
                            remember: remember,
                            rules: rules,
                          ),
                      onAnswerQuestion: (question, answers) =>
                          widget.store.respondToPermission(
                            question.requestId,
                            answers != null,
                            answers: answers ?? const {},
                          ),
                      onDismissError: (err) => widget.store
                          .dismissConversationError(conv.id, err.id),
                      onClearErrors: () =>
                          widget.store.clearConversationErrors(conv.id),
                      onRetryError: conv.status == ConversationStatus.working
                          ? null
                          : (err) => widget.store.retryFailedTurn(err),
                      onFixAuthError: (err) {
                        final cmd = err.authLoginCommandFor(conv.provider);
                        if (cmd != null) _runInTerminal(cmd, execute: true);
                      },
                    ),
                  ],
                ),
              ),
            ),
            ConversationComposer(
              compact: compact,
              controller: draft,
              attachedPaths: attached,
              pickers: ConversationModelPicker(
                store: widget.store,
                conversation: conv,
              ),
              onAttach: _uploading > 0 ? null : _attachFiles,
              onRemoveAttachment: (path) => setState(
                () => widget.store.drafts.removeAttachment(conv.id, path),
              ),
              onSubmit: () => _submit(conv.id),
              // While a turn runs, a message can wait for it to finish
              // instead of going out right away.
              onQueue: conv.status == ConversationStatus.working
                  ? () => _submit(conv.id, queue: true)
                  : null,
              queued: widget.store.queuedMessages(conv.id),
              // Also while a permission prompt waits: Stop denies it.
              onStop: busyConversationStatuses.contains(conv.status)
                  ? () => widget.store.cancelActiveTurn(conv)
                  : null,
              onRemoveQueued: (i) =>
                  widget.store.removeQueuedMessage(conv.id, i),
              loadCommands: () => widget.store.slashCommandsFor(conv),
              commandsKey:
                  '${conv.provider.name}|${widget.store.workingDirectoryOf(conv)}',
            ),
          ],
        );
      },
    );
  }

  /// Starts a conversation in the selected project, keeping the current
  /// conversation's provider. The store selects it, which on phones also
  /// switches to the Chat tab.
  /// Opens Review Changes showing only [files], the files this
  /// conversation's last turn changed. [onReviewChanges] clears the filter,
  /// so it runs first. An empty [files] shows none (the turn changed nothing;
  /// the filter chip clears it); only null, when the turn's files are not
  /// known, shows every change. [open] picks which of them to show first;
  /// the list still has all of them.
  void _review(List<GitChangedFile>? files, {GitChangedFile? open}) {
    widget.onReviewChanges();
    if (files != null) widget.store.reviewTurnFiles(files, open: open);
  }

  Future<void> _newConversation() async {
    final store = widget.store;
    final current = store.selectedConversation.value;
    // The chat on screen decides the project: a new chat goes beside it.
    final projectId = current?.projectId ?? store.selectedProjectId.value;
    if (projectId == null) return;
    await store.createConversation(
      projectId: projectId,
      title: 'New Conversation',
      provider: current?.provider ?? ProviderKind.claudeCode,
    );
  }

  Future<void> _submit(String conversationId, {bool queue = false}) async {
    final input = _draft(conversationId);
    final attached = widget.store.drafts.attachmentsFor(conversationId);
    final text = input.text.trim();
    if (_uploading > 0) {
      _say('Wait for the attachment to upload');
      return;
    }
    if (text.isEmpty && attached.isEmpty) return;
    final prefix = attached.isEmpty
        ? ''
        : '${attached.map((p) => '@$p').join(' ')}\n';
    input.clear();
    setState(() => widget.store.drafts.clearAttachments(conversationId));
    final message = '$prefix$text'.trim();
    final offline = !widget.store.client.isConnected;
    try {
      if (queue) {
        await widget.store.queueMessage(conversationId, message);
      } else {
        await widget.store.sendMessage(conversationId, message);
      }
      if (offline) {
        _say(
          'Not connected to the Host. The message is queued and goes out '
          'when the connection is back.',
        );
      }
    } catch (e) {
      // Nothing went out: give the text back so it isn't lost.
      if (input.text.isEmpty) input.text = message;
      _say('Could not send the message: $e');
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(text)));
  }
}
