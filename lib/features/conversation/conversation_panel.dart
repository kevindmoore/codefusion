import 'package:codefusion/features/conversation/attachment_resolver.dart';
import 'package:codefusion/features/conversation/chat_display_items.dart';
import 'package:codefusion/features/conversation/conversation_alerts_panel.dart';
import 'package:codefusion/features/conversation/conversation_composer.dart';
import 'package:codefusion/features/conversation/conversation_empty_state.dart';
import 'package:codefusion/features/conversation/conversation_model_picker.dart';
import 'package:codefusion/features/conversation/conversation_scroll_buttons.dart';
import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:codefusion/features/conversation/read_group_tile.dart';
import 'package:codefusion/features/conversation/thinking_indicator.dart';
import 'package:codefusion/features/conversation/tool_run_tile.dart';
import 'package:codefusion/features/conversation/transcript_grouper.dart';
import 'package:codefusion/features/conversation/turn_edited_files.dart';
import 'package:codefusion/features/conversation/turn_changed_files_card.dart';
import 'package:codefusion/features/conversation/turn_status_chip.dart';
import 'package:codefusion/features/conversation/usage_chip.dart';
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
    this.attachments,
    this.pickFile,
  });

  final WorkspaceStore store;
  final VoidCallback onReviewChanges;

  /// Brings the Terminal panel forward after a command is typed into it.
  final VoidCallback? onOpenTerminal;

  /// Overrides for tests; by default phones upload through the Host client
  /// and files come from the platform file picker.
  final AttachmentResolver? attachments;
  final Future<XFile?> Function()? pickFile;

  /// Below this screen width (phones) the header and composer compact.
  static const compactWidth = 760.0;

  @override
  State<ConversationPanel> createState() => _ConversationPanelState();
}

class _ConversationPanelState extends State<ConversationPanel> {
  final _scrollController = ScrollController();
  final _grouper = TranscriptGrouper();

  /// Each conversation keeps its own draft and attachments, so switching
  /// chats never carries text or files into the wrong one.
  final _drafts = <String, TextEditingController>{};
  final _attached = <String, List<String>>{};
  String _lastStructure = '';
  String _lastContent = '';

  /// How close to the newest message still counts as "at the bottom".
  static const _nearBottom = 80.0;

  TextEditingController _draft(String cid) =>
      _drafts.putIfAbsent(cid, TextEditingController.new);
  List<String> _attachedTo(String cid) => _attached.putIfAbsent(cid, () => []);

  /// Uploads in progress; sending waits until they finish so a message
  /// never goes out without the file it was meant to carry.
  int _uploading = 0;

  late final AttachmentResolver _attachments =
      widget.attachments ??
      AttachmentResolver(
        upload: widget.store.client.uploadAttachment,
        hostUri: () =>
            widget.store.client.connectedUri ?? widget.store.client.uri,
      );

  Future<void> _runInTerminal(String command) async {
    final projectId =
        widget.store.selectedConversation.value?.projectId ??
        widget.store.selectedProjectId.value;
    if (projectId == null) return;
    final ok = await widget.store.terminals.typeCommand(projectId, command);
    if (!mounted) return;
    if (ok) {
      widget.onOpenTerminal?.call();
    } else {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Could not reach a Terminal.')),
      );
    }
  }

  Future<void> _attachFile() async {
    final conversationId = widget.store.selectedConversation.value?.id;
    final file = await (widget.pickFile ?? openFile)();
    if (file == null || conversationId == null || !mounted) return;
    setState(() => _uploading++);
    try {
      final path = await _attachments.hostPath(
        file,
        conversationId: conversationId,
      );
      // Goes to the chat it was picked in, even if another is open now.
      final attached = _attachedTo(conversationId);
      if (mounted && !attached.contains(path)) {
        setState(() => attached.add(path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Could not attach ${file.name}: $e')),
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
        _scrollController.jumpTo(0);
      }
    });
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
        final errors =
            widget.store.errorsByConversation.value[conv.id] ??
            const <ConversationError>[];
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
        final turnFiles = knownTurnFiles ?? const <GitChangedFile>[];
        final isAutoApprove = widget.store.autoApproveConversations.value
            .contains(conv.id);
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
        final attached = _attachedTo(conv.id);

        final scheme = Theme.of(context).colorScheme;
        final screen = MediaQuery.sizeOf(context);
        final compact = screen.width < ConversationPanel.compactWidth;
        // Height left once the on-screen keyboard is up; extras between the
        // transcript and the composer may use at most a quarter of it.
        final usableHeight =
            screen.height - MediaQuery.viewInsetsOf(context).bottom;
        return Column(
          children: [
            Container(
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
                      ConversationUsageChip(
                        store: widget.store,
                        conversation: conv,
                      ),
                      FilterChip(
                        label: const Text(
                          'Auto-approve',
                          style: TextStyle(fontSize: 12),
                        ),
                        tooltip: 'Auto-approve all commands in this chat',
                        selected: isAutoApprove,
                        visualDensity: VisualDensity.compact,
                        onSelected: (enabled) =>
                            widget.store.setAutoApprove(conv.id, enabled),
                      ),
                      if (conv.status == ConversationStatus.working)
                        OutlinedButton.icon(
                          onPressed: () => widget.store.cancelActiveTurn(conv),
                          icon: const Icon(
                            Icons.stop_circle_outlined,
                            size: 16,
                          ),
                          label: const Text('Cancel'),
                        ),
                      if (compact)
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
                        icon: const Icon(Icons.add_comment_outlined, size: 18),
                        onPressed: _newConversation,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  // Reversed so the newest message sits at offset 0: opening
                  // a long chat lays out only what is on screen, instead of
                  // every message to reach the bottom.
                  ListView.builder(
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
                          onReviewFile: (f) => _review([f]),
                        );
                      }
                      return switch (items[i]) {
                        ReadGroupItem group => ReadGroupTile(
                          key: ValueKey('reads-${group.id}'),
                          group: group,
                        ),
                        ToolRunItem run => ToolRunTile(
                          key: ValueKey('tools-${run.id}'),
                          run: run,
                          onOpenFileLink: (path, line) => widget.store
                              .openInExternalEditor(path, line: line),
                        ),
                        MessageItem(:final entry) => MessageBubble(
                          entry: entry,
                          onRunCommand: entry.role == 'user'
                              ? null
                              : (command) => _runInTerminal(command),
                          onOpenFileLink: (path, line) => widget.store
                              .openInExternalEditor(path, line: line),
                        ),
                      };
                    },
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
                maxHeight: usableHeight * (compact ? 0.25 : 0.35),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConversationAlertsPanel(
                      permissions: permissions,
                      errors: errors,
                      maxHeight: usableHeight * (compact ? 0.22 : 0.30),
                      onDenyPermission: (perm) => widget.store
                          .respondToPermission(perm.requestId, false),
                      onAllowOncePermission: (perm) => widget.store
                          .respondToPermission(perm.requestId, true),
                      onAllowAlwaysPermission: (_) =>
                          widget.store.setAutoApprove(conv.id, true),
                      onRememberPermission: (perm, allow, remember, rules) =>
                          widget.store.respondToPermission(
                            perm.requestId,
                            allow,
                            remember: remember,
                            rules: rules,
                          ),
                      onDismissError: (err) => widget.store
                          .dismissConversationError(conv.id, err.id),
                      onClearErrors: () =>
                          widget.store.clearConversationErrors(conv.id),
                      onRetryError: conv.status == ConversationStatus.working
                          ? null
                          : (err) => widget.store.retryFailedTurn(err),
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
              onAttach: _uploading > 0 ? null : _attachFile,
              onRemoveAttachment: (path) =>
                  setState(() => attached.remove(path)),
              onSubmit: () => _submit(conv.id),
              // While a turn runs, a message can wait for it to finish
              // instead of going out right away.
              onQueue: conv.status == ConversationStatus.working
                  ? () => _submit(conv.id, queue: true)
                  : null,
              queued: widget.store.queuedMessages(conv.id),
              onRemoveQueued: (i) =>
                  widget.store.removeQueuedMessage(conv.id, i),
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
  /// known, shows every change.
  void _review(List<GitChangedFile>? files) {
    widget.onReviewChanges();
    if (files != null) widget.store.reviewTurnFiles(files);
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
    final attached = _attachedTo(conversationId);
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
    setState(attached.clear);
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
