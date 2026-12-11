import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/conversation/clamped_text.dart';
import 'package:codefusion/features/conversation/permission_card.dart';
import 'package:codefusion/features/conversation/permission_summary.dart';
import 'package:codefusion/features/conversation/question_card.dart';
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
    this.onAnswerQuestion,
    required this.onDismissError,
    required this.onClearErrors,
    this.onRetryError,
    this.onFixAuthError,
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

  /// Sends the answers to an agent's question (question text to the choice),
  /// or `null` to skip it. Without this, questions show as permission cards.
  final void Function(PendingPermission question, Map<String, String>? answers)?
  onAnswerQuestion;
  final void Function(ConversationError error) onDismissError;
  final VoidCallback onClearErrors;

  /// Runs a failed turn again; `null` while a turn is running.
  final void Function(ConversationError error)? onRetryError;

  /// Starts interactive sign-in for an expired/missing provider login.
  final void Function(ConversationError error)? onFixAuthError;

  @override
  State<ConversationAlertsPanel> createState() =>
      _ConversationAlertsPanelState();
}

class _ConversationAlertsPanelState extends State<ConversationAlertsPanel> {
  late bool _expanded = _hasUrgent(widget);

  static bool _isRecoverableToolError(ConversationError e) =>
      e.kind == ConversationErrorKind.tool &&
      !e.isAuthError &&
      !e.title.startsWith('Permission denied');

  static bool _hasUrgent(ConversationAlertsPanel w) =>
      w.permissions.isNotEmpty ||
      w.errors.any((e) => !_isRecoverableToolError(e));

  @override
  void didUpdateWidget(covariant ConversationAlertsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Auto-expand when a new permission prompt or fatal/permission error
    // arrives; recoverable tool errors stay collapsed unless already open.
    final oldUrgentErrors = oldWidget.errors
        .where((e) => !_isRecoverableToolError(e))
        .length;
    final newUrgentErrors = widget.errors
        .where((e) => !_isRecoverableToolError(e))
        .length;
    if (widget.permissions.length > oldWidget.permissions.length ||
        newUrgentErrors > oldUrgentErrors) {
      _expanded = true;
    } else if (oldWidget.permissions.isEmpty &&
        oldWidget.errors.isEmpty &&
        (widget.permissions.isNotEmpty || widget.errors.isNotEmpty)) {
      _expanded = _hasUrgent(widget);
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
    final hasUrgentErrors = widget.errors.any(
      (e) => !_isRecoverableToolError(e),
    );
    final accentColor = hasPerms
        ? scheme.tertiary
        : hasUrgentErrors
        ? scheme.error
        : scheme.onSurfaceVariant;
    final headerBg = hasPerms
        ? scheme.tertiaryContainer.withValues(alpha: 0.45)
        : hasUrgentErrors
        ? scheme.errorContainer.withValues(alpha: 0.45)
        : scheme.surfaceContainerHigh;

    // Questions are not approvals: say what is being asked of the user.
    final questionCount = widget.onAnswerQuestion == null
        ? 0
        : widget.permissions.where((p) => p.isQuestion).length;
    final approvalCount = widget.permissions.length - questionCount;
    final parts = <String>[
      if (approvalCount > 0)
        approvalCount == 1
            ? '1 Approval Needed'
            : '$approvalCount Approvals Needed',
      if (questionCount > 0)
        questionCount == 1 ? '1 Question' : '$questionCount Questions',
      if (hasErrors)
        hasUrgentErrors
            ? (widget.errors.length == 1
                  ? '1 Error'
                  : '${widget.errors.length} Errors')
            : (widget.errors.length == 1
                  ? '1 Tool Notice'
                  : '${widget.errors.length} Tool Notices'),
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
                    hasPerms
                        ? Icons.gpp_maybe_outlined
                        : hasUrgentErrors
                        ? Icons.error_outline
                        : Icons.info_outline,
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
                      if (perm.isQuestion && widget.onAnswerQuestion != null)
                        QuestionCard(
                          key: ValueKey('question-${perm.requestId}'),
                          permission: perm,
                          onAnswer: (answers) =>
                              widget.onAnswerQuestion!(perm, answers),
                          onSkip: () => widget.onAnswerQuestion!(perm, null),
                        )
                      else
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
                        onSignIn:
                            err.isAuthError && widget.onFixAuthError != null
                            ? () => widget.onFixAuthError!(err)
                            : null,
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
    this.onSignIn,
    this.onRetry,
  });

  final ConversationError error;
  final VoidCallback onDismiss;
  final VoidCallback? onSignIn;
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
    // The command is shown once, in its own box; a message that repeats it
    // (denials do) is shortened so a long script doesn't fill the card.
    final showParam = extractedParam != null && extractedParam.isNotEmpty;
    final message = withoutEchoedCommand(error.message, extractedParam);
    final quiet =
        error.kind == ConversationErrorKind.tool &&
        !error.isAuthError &&
        !error.title.startsWith('Permission denied');
    final cardColor = quiet
        ? scheme.surfaceContainerHigh
        : scheme.errorContainer;
    final fgColor = quiet ? scheme.onSurfaceVariant : scheme.onErrorContainer;
    final mono = TextStyle(
      fontSize: 11,
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      color: fgColor,
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: cardColor,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                quiet ? Icons.info_outline : Icons.error_outline,
                size: 16,
                color: fgColor,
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
                      color: quiet ? scheme.onSurface : fgColor,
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
                      child: ClampedSelectableText(
                        text: extractedParam,
                        style: mono.copyWith(fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                  const SizedBox(height: 2),
                  ClampedSelectableText(
                    text: message,
                    style: mono,
                    maxLines: 6,
                  ),
                ],
              ),
            ),
            if (onSignIn != null)
              FilledButton.tonalIcon(
                onPressed: onSignIn,
                icon: const Icon(Icons.login, size: 14),
                label: const Text('Sign in', style: TextStyle(fontSize: 11)),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
              icon: Icon(Icons.close, size: 15, color: fgColor),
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
