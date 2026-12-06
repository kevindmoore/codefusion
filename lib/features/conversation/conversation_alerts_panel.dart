import 'package:codefusion/features/conversation/permission_card.dart';
import 'package:codefusion/features/conversation/permission_summary.dart';
import 'package:codefusion/features/home/state/conversation_error.dart';
import 'package:codefusion/features/home/state/pending_permission.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Bottom-attached panel in the conversation view that surfaces pending
/// permission requests (Deny / Allow Once / Allow Always) and execution errors
/// so they never scroll out of sight.
class ConversationAlertsPanel extends StatefulWidget {
  const ConversationAlertsPanel({
    super.key,
    required this.permissions,
    required this.errors,
    required this.maxHeight,
    required this.onDenyPermission,
    required this.onAllowOncePermission,
    required this.onAllowAlwaysPermission,
    this.onRememberPermission,
    required this.onDismissError,
    required this.onClearErrors,
    this.onRetryError,
  });

  final List<PendingPermission> permissions;
  final List<ConversationError> errors;
  final double maxHeight;
  final void Function(PendingPermission permission) onDenyPermission;
  final void Function(PendingPermission permission) onAllowOncePermission;
  final void Function(PendingPermission permission) onAllowAlwaysPermission;

  /// Answers a prompt and saves the answer as "Always" rules.
  final void Function(
    PendingPermission permission,
    bool allow,
    PermissionRemember remember,
    List<String> rules,
  )?
  onRememberPermission;
  final void Function(ConversationError error) onDismissError;
  final VoidCallback onClearErrors;

  /// Runs a failed turn again; `null` while a turn is running.
  final void Function(ConversationError error)? onRetryError;

  @override
  State<ConversationAlertsPanel> createState() =>
      _ConversationAlertsPanelState();
}

class _ConversationAlertsPanelState extends State<ConversationAlertsPanel> {
  bool _expanded = true;

  @override
  void didUpdateWidget(covariant ConversationAlertsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Auto-expand when a new permission request or error arrives.
    if (widget.permissions.length > oldWidget.permissions.length ||
        widget.errors.length > oldWidget.errors.length) {
      _expanded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.permissions.isEmpty && widget.errors.isEmpty) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final hasPerms = widget.permissions.isNotEmpty;
    final hasErrors = widget.errors.isNotEmpty;
    final accentColor = hasPerms ? scheme.tertiary : scheme.error;
    final headerBg = hasPerms
        ? scheme.tertiaryContainer.withValues(alpha: 0.45)
        : scheme.errorContainer.withValues(alpha: 0.45);

    final parts = <String>[
      if (hasPerms)
        widget.permissions.length == 1
            ? '1 Approval Needed'
            : '${widget.permissions.length} Approvals Needed',
      if (hasErrors)
        widget.errors.length == 1
            ? '1 Error'
            : '${widget.errors.length} Errors',
    ];

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(
          top: BorderSide(color: accentColor.withValues(alpha: 0.4)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Container(
              width: double.infinity,
              color: headerBg,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  Icon(
                    hasPerms ? Icons.gpp_maybe_outlined : Icons.error_outline,
                    size: 16,
                    color: accentColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      parts.join(' · '),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  if (hasErrors)
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: widget.onClearErrors,
                      child: const Text(
                        'Clear errors',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Icon(
                    _expanded ? Icons.expand_more : Icons.expand_less,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: widget.maxHeight),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final perm in widget.permissions)
                      PermissionCard(
                        permission: perm,
                        onDeny: () => widget.onDenyPermission(perm),
                        onAllowOnce: () => widget.onAllowOncePermission(perm),
                        onAllowAlways: () =>
                            widget.onAllowAlwaysPermission(perm),
                        onRemember: widget.onRememberPermission == null
                            ? null
                            : (allow, remember, rules) =>
                                  widget.onRememberPermission!(
                                    perm,
                                    allow,
                                    remember,
                                    rules,
                                  ),
                      ),
                    for (final err in widget.errors)
                      _ErrorAlertCard(
                        error: err,
                        onDismiss: () => widget.onDismissError(err),
                        onRetry:
                            err.kind == ConversationErrorKind.turn &&
                                widget.onRetryError != null
                            ? () => widget.onRetryError!(err)
                            : null,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ErrorAlertCard extends StatelessWidget {
  const _ErrorAlertCard({
    required this.error,
    required this.onDismiss,
    this.onRetry,
  });

  final ConversationError error;
  final VoidCallback onDismiss;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rawInput = error.toolInput?.trim();
    final extractedParam = rawInput != null && rawInput.isNotEmpty
        ? PermissionSummary.fromPermission(
            error.toolName ?? 'Tool',
            rawInput,
          ).detail
        : null;
    final showParam =
        extractedParam != null &&
        extractedParam.isNotEmpty &&
        !error.message.contains(extractedParam);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.error_outline,
                size: 16,
                color: scheme.onErrorContainer,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    error.title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.onErrorContainer,
                    ),
                  ),
                  if (showParam) ...[
                    const SizedBox(height: 3),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: SelectableText(
                        extractedParam,
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w500,
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 2),
                  SelectableText(
                    error.message,
                    style: TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: scheme.onErrorContainer,
                    ),
                  ),
                ],
              ),
            ),
            if (onRetry != null)
              TextButton.icon(
                onPressed: onRetry,
                icon: Icon(
                  Icons.refresh,
                  size: 14,
                  color: scheme.onErrorContainer,
                ),
                label: Text(
                  error.isLostSession ? 'Retry in new session' : 'Retry',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onErrorContainer,
                  ),
                ),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            IconButton(
              tooltip: 'Dismiss error',
              icon: Icon(Icons.close, size: 15, color: scheme.onErrorContainer),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(4),
              onPressed: onDismiss,
            ),
          ],
        ),
      ),
    );
  }
}
