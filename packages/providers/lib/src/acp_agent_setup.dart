/// What one ACP agent needs beyond the shared protocol. The defaults suit
/// Antigravity and OpenCode, which need nothing extra.
class AcpAgentSetup {
  const AcpAgentSetup();

  /// The name of the session option that sets the reasoning effort.
  String get effortConfigId => 'thought_level';

  /// Slash commands not offered in the composer.
  Set<String> get hiddenCommands => const {};

  /// The arguments to start the agent with; [base] are the adapter's own.
  /// [protectedRules] must stay refused (Claude permission syntax).
  List<String> arguments(
    List<String> base,
    String workingDirectory,
    List<String> protectedRules,
  ) => base;

  /// Prepares whatever the agent reads at start, and returns the variables
  /// to add to its environment. A failure here fails the turn: the agent
  /// must not run half set up.
  Future<Map<String, String>> prepare() async => const {};

  /// A readable form of the agent's [error] text, or `null` to keep it.
  String? explain(String error) => null;
}
