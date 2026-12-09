/// Which model classifies turns for Auto mode.
enum RouterBackend {
  /// Claude Haiku through the user's signed-in `claude` CLI, on their Claude
  /// plan. Never an API key. The default.
  claude,

  /// The user's own OpenAI-compatible server (LM Studio, Ollama, ...).
  local,
}
