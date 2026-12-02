import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:codefusion/features/conversation/permission_card.dart';
import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/conversation/turn_changed_files_card.dart';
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
          return const Center(
            child: Text('Select or create a conversation to begin.'),
          );
        }

        final entries =
            widget.store.messagesByConversation.value[conv.id] ??
            const <ChatEntry>[];
        final permissions = widget.store.pendingPermissions.value
            .where((p) => p.conversationId == conv.id)
            .toList();
        final turnFiles =
            widget.store.turnChangedFilesByConversation.value[conv.id] ??
            const <GitChangedFile>[];
        final isAutoApprove = widget.store.autoApproveConversations.value
            .contains(conv.id);
        final lastLen = entries.isNotEmpty ? entries.last.text.length : 0;
        _scrollToBottomIfNeeded(
          '${conv.id}:${entries.length}:$lastLen:${conv.status.name}:${permissions.length}:${turnFiles.length}',
        );

        final models =
            widget.store.modelsByProvider.value[conv.provider] ??
            conv.provider.fallbackModels;
        final activeModelOption = models.firstWhere(
          (m) => m.id == conv.model,
          orElse: () => models.first,
        );
        final activeModel = activeModelOption.id;
        final levels = activeModelOption.levels;
        final activeLevel = levels.isEmpty
            ? null
            : (conv.effort != null && levels.contains(conv.effort))
            ? conv.effort!
            : (levels.contains('medium') ? 'medium' : levels.first);

        return Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                border: Border(
                  bottom: BorderSide(color: Theme.of(context).dividerColor),
                ),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 200),
                        child: Text(
                          conv.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownButton<ProviderKind>(
                        value: conv.provider,
                        isDense: true,
                        underline: const SizedBox.shrink(),
                        onChanged: (next) {
                          if (next != null) {
                            widget.store.switchProvider(conv, next);
                          }
                        },
                        items: ProviderKind.values
                            .map(
                              (p) => DropdownMenuItem(
                                value: p,
                                child: Text(
                                  p.displayName,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      DropdownButton<String>(
                        value: activeModel,
                        isDense: true,
                        underline: const SizedBox.shrink(),
                        onChanged: (nextModel) {
                          if (nextModel != null) {
                            final nextLevels = models
                                .firstWhere(
                                  (m) => m.id == nextModel,
                                  orElse: () => models.first,
                                )
                                .levels;
                            final nextEffort =
                                (conv.effort != null &&
                                    nextLevels.contains(conv.effort))
                                ? conv.effort
                                : (nextLevels.contains('medium')
                                      ? 'medium'
                                      : (nextLevels.isNotEmpty
                                            ? nextLevels.first
                                            : null));
                            widget.store.updateConversation(
                              conv.copyWith(
                                model: nextModel,
                                effort: nextEffort,
                              ),
                            );
                          }
                        },
                        items: [
                          for (final m in models)
                            DropdownMenuItem<String>(
                              value: m.id,
                              child: Text(
                                m.label,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                        ],
                      ),
                      if (activeLevel != null)
                        DropdownButton<String>(
                          value: activeLevel,
                          isDense: true,
                          underline: const SizedBox.shrink(),
                          onChanged: (nextLevel) {
                            if (nextLevel != null) {
                              widget.store.updateConversation(
                                conv.copyWith(effort: nextLevel),
                              );
                            }
                          },
                          items: [
                            for (final level in levels)
                              DropdownMenuItem<String>(
                                value: level,
                                child: Text(
                                  formatEffortLabel(level),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                          ],
                        ),
                    ],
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
                      FilledButton.tonalIcon(
                        onPressed: widget.onReviewChanges,
                        icon: const Icon(Icons.difference, size: 16),
                        label: const Text('Review Changes'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(12),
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
            for (final perm in permissions)
              PermissionCard(
                permission: perm,
                onDeny: () =>
                    widget.store.respondToPermission(perm.requestId, false),
                onAllowOnce: () =>
                    widget.store.respondToPermission(perm.requestId, true),
                onAllowAlways: () => widget.store.setAutoApprove(conv.id, true),
              ),
            if (_attachedPaths.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final path in _attachedPaths)
                      InputChip(
                        label: Text(
                          path.split('/').last,
                          style: const TextStyle(fontSize: 11),
                        ),
                        onDeleted: () =>
                            setState(() => _attachedPaths.remove(path)),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Attach File',
                    icon: const Icon(Icons.attach_file, size: 18),
                    onPressed: _attachFile,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Assign development work...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _submit(conv.id),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => _submit(conv.id),
                    icon: const Icon(Icons.send, size: 16),
                    label: const Text('Send'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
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

class _TurnStatusChip extends StatelessWidget {
  const _TurnStatusChip({required this.status});

  final ConversationStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (label, color, icon) = switch (status) {
      ConversationStatus.working => ('Thinking...', scheme.primary, null),
      ConversationStatus.completed => (
        'Done',
        Colors.green,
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
        Colors.green,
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
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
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
