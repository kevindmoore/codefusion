import 'package:core/core.dart';

class ContextHandoffBuilder {
  static String buildHandoffPrompt({
    required ProviderKind fromProvider,
    required ProviderKind toProvider,
    required String conversationTitle,
    required List<String> recentMessages,
    List<String> modifiedFiles = const [],
    String? projectRules,
  }) {
    final header = fromProvider == toProvider
        ? 'Continuing conversation "$conversationTitle" on ${toProvider.name}.'
        : 'Continuing conversation "$conversationTitle" (switched from ${fromProvider.name} to ${toProvider.name}).';
    final buffer = StringBuffer()
      ..writeln('# CodeFusion Provider Handoff')
      ..writeln(header)
      ..writeln();

    if (projectRules != null && projectRules.trim().isNotEmpty) {
      buffer
        ..writeln('## Project Rules')
        ..writeln(projectRules.trim())
        ..writeln();
    }

    if (modifiedFiles.isNotEmpty) {
      buffer
        ..writeln('## Modified Files')
        ..writeln(modifiedFiles.map((f) => '- $f').join('\n'))
        ..writeln();
    }

    if (recentMessages.isNotEmpty) {
      buffer
        ..writeln('## Recent Context')
        ..writeln(recentMessages.take(8).join('\n---\n'))
        ..writeln();
    }

    buffer.writeln('Continue assisting with the active assignment.');
    return buffer.toString();
  }
}
