import 'dart:convert';

/// One choice offered for an [AgentQuestion].
class AgentQuestionOption {
  const AgentQuestionOption({required this.label, this.description = ''});

  final String label;
  final String description;
}

/// A question the agent put to the user (Claude's `AskUserQuestion` tool),
/// with the answers it offers.
class AgentQuestion {
  const AgentQuestion({
    required this.question,
    this.header = '',
    this.options = const [],
    this.multiSelect = false,
  });

  /// The question as asked; also the key its answer is sent back under.
  final String question;

  /// A word or two naming the question, shown as a tag.
  final String header;
  final List<AgentQuestionOption> options;

  /// Whether several options may be chosen.
  final bool multiSelect;

  /// The questions in the tool input [json]. Anything that is not a question
  /// with text is skipped, so a malformed request yields fewer questions
  /// rather than an error.
  static List<AgentQuestion> parseAll(String json) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } catch (_) {
      return const [];
    }
    if (decoded is! Map) return const [];
    final raw = decoded['questions'];
    if (raw is! List) return const [];
    final questions = <AgentQuestion>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final text = (item['question'] as Object?)?.toString().trim() ?? '';
      if (text.isEmpty) continue;
      final options = <AgentQuestionOption>[];
      final rawOptions = item['options'];
      if (rawOptions is List) {
        for (final o in rawOptions) {
          if (o is Map) {
            final label = (o['label'] as Object?)?.toString().trim() ?? '';
            if (label.isEmpty) continue;
            options.add(
              AgentQuestionOption(
                label: label,
                description:
                    (o['description'] as Object?)?.toString().trim() ?? '',
              ),
            );
          } else if (o is String && o.trim().isNotEmpty) {
            options.add(AgentQuestionOption(label: o.trim()));
          }
        }
      }
      questions.add(
        AgentQuestion(
          question: text,
          header: (item['header'] as Object?)?.toString().trim() ?? '',
          options: options,
          multiSelect: item['multiSelect'] == true,
        ),
      );
    }
    return questions;
  }
}
