import 'package:core/core.dart';

class ConversationError {
  const ConversationError({
    required this.id,
    required this.conversationId,
    required this.title,
    required this.message,
    this.toolName,
    this.toolInput,
    this.kind = ConversationErrorKind.turn,
    required this.createdAt,
  });

  final String id;
  final String conversationId;
  final String title;
  final String message;
  final String? toolName;
  final String? toolInput;
  final ConversationErrorKind kind;
  final DateTime createdAt;

  /// Claude can't resume a session it no longer has; a retry must start a
  /// new one.
  bool get isLostSession {
    final m = message.toLowerCase();
    return m.contains('no conversation found') ||
        (m.contains('session') && m.contains('not found'));
  }

  /// True when the provider rejected the turn because its login expired or
  /// is missing. Provider CLI errors can arrive as `kind: tool` with no
  /// [toolName] (e.g. Claude's `Execution error` followed by exit code 1),
  /// whereas failures from an actual tool call carry a [toolName].
  bool get isAuthError {
    if (toolName != null) return false;
    final m = message.toLowerCase();
    return m.contains('failed to authenticate') ||
        m.contains('claude auth login') ||
        m.contains('codex login') ||
        m.contains('grok is not signed in') ||
        m.contains('oauth token') ||
        m.contains('not logged in') ||
        m.contains('please run /login') ||
        m.contains('login reached its time limit') ||
        m.contains('authentication_error') ||
        (m.contains('authenticat') &&
            (m.contains('expired') ||
                m.contains('sign in') ||
                m.contains('log in')));
  }

  /// CLI command that renews sign-in for [provider], or `null` when this is
  /// not an authentication failure or the provider has no CLI login command.
  String? authLoginCommandFor(ProviderKind provider) {
    if (!isAuthError) return null;
    final m = message.toLowerCase();
    if (m.contains('claude auth login')) return 'claude auth login';
    if (m.contains('codex login')) return 'codex login';
    return switch (provider) {
      ProviderKind.claudeCode => 'claude auth login',
      ProviderKind.codex => 'codex login',
      ProviderKind.grok => 'grok login',
      ProviderKind.antigravity ||
      ProviderKind.openCode ||
      ProviderKind.lmStudio => null,
    };
  }
}

enum ConversationErrorKind {
  /// A tool call failed inside a turn. The agent often works past it; when
  /// the turn then completes, the error is resolved.
  tool,

  /// The turn itself failed. The user can retry it.
  turn,
}
