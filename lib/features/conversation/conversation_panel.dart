import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/conversation/conversation_alerts_panel.dart';
import 'package:codefusion/features/conversation/conversation_composer.dart';
import 'package:codefusion/features/conversation/conversation_model_picker.dart';
import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:codefusion/features/conversation/turn_changed_files_card.dart';
import 'package:codefusion/features/conversation/turn_review_summary_bar.dart';
import 'package:codefusion/features/home/state/workspace_agent_events.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class ConversationPanel extends StatefulWidget {
  const ConversationPanel({
    super.key,
    required this.store,
    required this.onReviewChanges,
  });

  final WorkspaceStore store;
  final VoidCallback onReviewChanges;

  /// Below this screen width (phones) the header and composer compact.
  static const compactWidth = 760.0;

  @override
  State<ConversationPanel> createState() => _ConversationPanelState();
}

class _ConversationPanelState extends State<ConversationPanel> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  final List<String> _attachedPaths = [];
  String _lastScrollSignature = '';

  Future<void> _attachFile() async {
    final file = await openFile();
    if (file != null && !_attachedPaths.contains(file.path)) {
      setState(() => _attachedPaths.add(file.path));
    }
  }

  void _scrollToBottomIfNeeded(String signature) {
    if (signature == _lastScrollSignature) return;
    _lastScrollSignature = signature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final conv = widget.store.selectedConversation.value;
        if (conv == null) {
          return _EmptyConversation(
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
        final turnFiles =
            widget.store.turnChangedFilesByConversation.value[conv.id] ??
            const <GitChangedFile>[];
        final workspaceFiles = widget.store.changedFiles.value;
        final isAutoApprove = widget.store.autoApproveConversations.value
            .contains(conv.id);
        final lastLen = entries.isNotEmpty ? entries.last.text.length : 0;
        _scrollToBottomIfNeeded(
          '${conv.id}:${entries.length}:$lastLen:${conv.status.name}:${permissions.length}:${turnFiles.length}',
        );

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
                        _TurnStatusChip(status: conv.status),
                      FilterChip(
                        label: const Text(
                          'Auto',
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
                          onPressed: widget.onReviewChanges,
                        )
                      else
                        FilledButton.tonalIcon(
                          onPressed: widget.onReviewChanges,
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
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                itemCount:
                    entries.length +
                    (conv.status == ConversationStatus.working
                        ? 1
                        : (turnFiles.isNotEmpty ? 1 : 0)),
                itemBuilder: (context, i) {
                  if (i == entries.length) {
                    if (conv.status == ConversationStatus.working) {
                      return const _ThinkingIndicator();
                    }
                    return TurnChangedFilesCard(
                      files: turnFiles,
                      onReviewAll: () {
                        widget.store.reviewTurnFiles(turnFiles);
                        widget.onReviewChanges();
                      },
                      onReviewFile: (f) {
                        widget.store.reviewTurnFiles([f]);
                        widget.onReviewChanges();
                      },
                    );
                  }
                  return MessageBubble(
                    entry: entries[i],
                    onOpenFileLink: (path, line) =>
                        widget.store.openInExternalEditor(path, line: line),
                  );
                },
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
                      onDismissError: (err) => widget.store
                          .dismissConversationError(conv.id, err.id),
                      onClearErrors: () =>
                          widget.store.clearConversationErrors(conv.id),
                    ),
                    if (turnFiles.isEmpty &&
                        workspaceFiles.isNotEmpty &&
                        conv.status != ConversationStatus.working)
                      TurnReviewSummaryBar(
                        files: workspaceFiles,
                        onReview: widget.onReviewChanges,
                      ),
                  ],
                ),
              ),
            ),
            ConversationComposer(
              compact: compact,
              controller: _inputController,
              attachedPaths: _attachedPaths,
              pickers: ConversationModelPicker(
                store: widget.store,
                conversation: conv,
              ),
              onAttach: _attachFile,
              onRemoveAttachment: (path) =>
                  setState(() => _attachedPaths.remove(path)),
              onSubmit: () => _submit(conv.id),
            ),
          ],
        );
      },
    );
  }

  /// Starts a conversation in the selected project, keeping the current
  /// conversation's provider. The store selects it, which on phones also
  /// switches to the Chat tab.
  Future<void> _newConversation() async {
    final store = widget.store;
    final current = store.selectedConversation.value;
    final projectId = store.selectedProjectId.value ?? current?.projectId;
    if (projectId == null) return;
    await store.createConversation(
      projectId: projectId,
      title: 'New Conversation',
      provider: current?.provider ?? ProviderKind.claudeCode,
    );
  }

  void _submit(String conversationId) {
    final text = _inputController.text.trim();
    if (text.isEmpty && _attachedPaths.isEmpty) return;
    final prefix = _attachedPaths.isEmpty
        ? ''
        : '${_attachedPaths.map((p) => '@$p').join(' ')}\n';
    _inputController.clear();
    setState(() => _attachedPaths.clear());
    widget.store.sendMessage(conversationId, '$prefix$text'.trim());
  }
}

class _EmptyConversation extends StatelessWidget {
  const _EmptyConversation({
    required this.hasProject,
    required this.onNewConversation,
  });

  final bool hasProject;
  final VoidCallback onNewConversation;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.forum_outlined, size: 32, color: scheme.outline),
            const SizedBox(height: 12),
            Text(
              hasProject
                  ? 'No conversation selected.'
                  : 'Pick a project first, then start a conversation.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (hasProject) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onNewConversation,
                icon: const Icon(Icons.add_comment_outlined, size: 16),
                label: const Text('New Conversation'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TurnStatusChip extends StatelessWidget {
  const _TurnStatusChip({required this.status});

  final ConversationStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cf = context.cfColors;
    final (label, color, icon) = switch (status) {
      ConversationStatus.working => ('Thinking...', scheme.primary, null),
      ConversationStatus.completed => (
        'Done',
        cf.added,
        Icons.check_circle_outline,
      ),
      ConversationStatus.failed => (
        'Failed',
        scheme.error,
        Icons.error_outline,
      ),
      ConversationStatus.waitingForPermission => (
        'Needs Approval',
        scheme.tertiary,
        Icons.gpp_maybe_outlined,
      ),
      ConversationStatus.waitingForInput => (
        'Waiting for Input',
        scheme.secondary,
        Icons.hourglass_empty,
      ),
      ConversationStatus.reviewReady => (
        'Review Ready',
        cf.added,
        Icons.rate_review_outlined,
      ),
      ConversationStatus.idle => ('', scheme.outline, null),
    };
    if (label.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status == ConversationStatus.working)
            SizedBox(
              width: 11,
              height: 11,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else if (icon != null)
            Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThinkingIndicator extends StatelessWidget {
  const _ThinkingIndicator();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        MessageBubble.assistantIndent,
        8,
        4,
        8,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Agent is thinking and working...',
            style: TextStyle(
              fontSize: 12,
              fontStyle: FontStyle.italic,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
