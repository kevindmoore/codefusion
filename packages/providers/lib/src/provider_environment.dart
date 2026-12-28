import 'dart:io';

/// The environment every provider CLI is started with.
///
/// CodeFusion runs providers on the user's subscription logins only. If a
/// paid API key is in the Host's environment, a CLI may silently prefer it
/// and bill the user, so those keys are never passed on.
class ProviderEnvironment {
  const ProviderEnvironment._();

  /// Keys that would switch a provider CLI to paid API billing: API keys,
  /// and the settings that send Claude Code to a cloud or a proxy endpoint
  /// billed per token instead of the subscription.
  static const paidApiKeys = {
    'OPENAI_API_KEY',
    'ANTHROPIC_API_KEY',
    'ANTHROPIC_AUTH_TOKEN',
    'ANTHROPIC_BASE_URL',
    'OPENROUTER_API_KEY',
    'GEMINI_API_KEY',
    'GOOGLE_API_KEY',
    'XAI_API_KEY',
    'GROK_DEPLOYMENT_KEY',
    'CLAUDE_CODE_USE_BEDROCK',
    'CLAUDE_CODE_USE_VERTEX',
  };

  /// A copy of [base] (the Host's environment by default) without
  /// [paidApiKeys]. Pass it with `includeParentEnvironment: false` so the
  /// removed keys are not merged back in.
  static Map<String, String> forChild([Map<String, String>? base]) =>
      Map<String, String>.from(base ?? Platform.environment)
        ..removeWhere((key, _) => paidApiKeys.contains(key));

  /// A readable message for a CLI that could not be started. A missing
  /// executable ([error] a [ProcessException] with ENOENT) says which
  /// program and which `PATH` were tried, instead of the bare "No such file
  /// or directory"; anything else is [error]'s own text.
  static String startFailure(
    Object error,
    String executable, [
    Map<String, String>? environment,
  ]) {
    if (error is ProcessException && error.errorCode == 2) {
      final path = (environment ?? Platform.environment)['PATH'] ?? '';
      final where = executable.contains('/')
          ? 'at $executable'
          : 'on the Host\'s PATH ($path)';
      return '`$executable` was not found $where. Check that it is '
          'installed (Setup lists what the Host can find) and restart the '
          'Host if it was installed after the Host started.';
    }
    return error.toString();
  }
}
