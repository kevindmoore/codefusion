import 'package:codefusion_host/src/routing/claude_cli_classifier.dart';
import 'package:codefusion_host/src/routing/openai_compat_classifier.dart';
import 'package:core/core.dart';

/// Sends a classification to the backend the user chose: Claude through
/// the CLI (default) or their local OpenAI-compatible server.
class RouterClassifier {
  RouterClassifier({OpenAiCompatClassifier? local, ClaudeCliClassifier? claude})
    : local = local ?? OpenAiCompatClassifier(),
      claude = claude ?? ClaudeCliClassifier();

  final OpenAiCompatClassifier local;
  final ClaudeCliClassifier claude;

  Future<Classification> classify(
    RouterEndpointConfig config, {
    required String prompt,
    int? trackedFiles,
    String? earlierRequest,
  }) => switch (config.backend) {
    RouterBackend.claude => claude.classify(
      config,
      prompt: prompt,
      trackedFiles: trackedFiles,
      earlierRequest: earlierRequest,
    ),
    RouterBackend.local => local.classify(
      config,
      prompt: prompt,
      trackedFiles: trackedFiles,
      earlierRequest: earlierRequest,
    ),
  };
}
