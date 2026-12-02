class ReviewComment {
  const ReviewComment({
    required this.id,
    required this.filePath,
    required this.lineNumber,
    required this.text,
    required this.createdAt,
  });

  final String id;
  final String filePath;
  final int lineNumber;
  final String text;
  final DateTime createdAt;
}
