/// A command the user can type as `/name` in a conversation: one the
/// provider's CLI runs itself (Claude's `/compact`, Antigravity's `/goal`) or
/// one CodeFusion maps to the CLI (Codex's `/review`).
class SlashCommand {
  const SlashCommand({
    required this.name,
    this.description = '',
    this.argumentHint = '',
  });

  factory SlashCommand.fromJson(Map<String, Object?> json) => SlashCommand(
    name: json['name'] as String? ?? '',
    description: json['description'] as String? ?? '',
    argumentHint: json['argumentHint'] as String? ?? '',
  );

  /// Without the leading `/`.
  final String name;
  final String description;

  /// What may follow the name, e.g. `[instructions]`; empty when nothing.
  final String argumentHint;

  Map<String, Object?> toJson() => {
    'name': name,
    'description': description,
    'argumentHint': argumentHint,
  };

  /// The command [text] starts with (`compact` for `/compact keep tests`),
  /// or `null` when it is not a slash command. A path such as `/usr/bin` is
  /// not one: a name has no further `/`.
  static String? nameOf(String text) {
    final match = _command.firstMatch(text.trimLeft());
    return match?.group(1);
  }

  /// What follows the command name in [text], trimmed; empty when nothing.
  static String argumentsOf(String text) {
    final trimmed = text.trimLeft();
    final match = _command.firstMatch(trimmed);
    if (match == null) return '';
    return trimmed.substring(match.end).trim();
  }

  static final _command = RegExp(r'^/([A-Za-z0-9][\w:.-]*)(?=\s|$)');

  @override
  bool operator ==(Object other) =>
      other is SlashCommand &&
      other.name == name &&
      other.description == description &&
      other.argumentHint == argumentHint;

  @override
  int get hashCode => Object.hash(name, description, argumentHint);

  @override
  String toString() => 'SlashCommand(/$name)';
}
