/// A note left on one line of a diff while reviewing changes.
class ReviewComment {
  const ReviewComment({
    required this.id,
    required this.filePath,
    required this.lineNumber,
    required this.text,
    required this.createdAt,
    this.deleted = false,
    this.lineText = '',
  });

  final String id;
  final String filePath;

  /// The line in the new file, or in the old file when [deleted].
  final int lineNumber;
  final String text;
  final DateTime createdAt;

  /// Whether the comment is on a line the change removed.
  final bool deleted;

  /// The code on the commented line, quoted to the agent.
  final String lineText;

  /// Whether this comment belongs on the diff line numbered [newLine] in the
  /// new file and [oldLine] in the old one.
  bool isOn({int? newLine, int? oldLine}) => deleted
      ? newLine == null && oldLine == lineNumber
      : newLine == lineNumber;

  ReviewComment copyWith({String? text}) => ReviewComment(
    id: id,
    filePath: filePath,
    lineNumber: lineNumber,
    text: text ?? this.text,
    createdAt: createdAt,
    deleted: deleted,
    lineText: lineText,
  );

  /// The label shown next to the comment, such as "L42" or "L42 (deleted)".
  String get lineLabel => deleted ? 'L$lineNumber (deleted)' : 'L$lineNumber';

  /// The message sent to the agent for [comments], grouped by file in order.
  static String message(List<ReviewComment> comments) {
    final buffer = StringBuffer(
      'Review comments on your changes. Answer each question, and change '
      'code only where a comment asks for it.\n',
    );
    for (final c in comments) {
      final where = c.deleted
          ? '${c.filePath}, deleted line ${c.lineNumber} of the old file'
          : '${c.filePath}:${c.lineNumber}';
      buffer.write('\n$where\n');
      final code = c.lineText.trim();
      if (code.isNotEmpty) buffer.write('> $code\n');
      buffer.write('${c.text}\n');
    }
    return buffer.toString().trimRight();
  }
}
