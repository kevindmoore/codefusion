/// Splits and joins command-line arguments typed into a single text field.
///
/// Quotes group words (`--name "my app"` is two arguments) and are removed.
/// Nothing is passed through a shell, so `$VAR`, globs and pipes stay as
/// typed.
abstract final class RunnerArgs {
  static List<String> split(String text) {
    final args = <String>[];
    final current = StringBuffer();
    var inToken = false;
    String? quote;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (quote != null) {
        if (c == quote) {
          quote = null;
        } else if (c == r'\' && quote == '"' && i + 1 < text.length) {
          current.write(text[++i]);
        } else {
          current.write(c);
        }
      } else if (c == '"' || c == "'") {
        quote = c;
        inToken = true;
      } else if (c.trim().isEmpty) {
        if (inToken) {
          args.add(current.toString());
          current.clear();
          inToken = false;
        }
      } else {
        current.write(c);
        inToken = true;
      }
    }
    if (inToken) args.add(current.toString());
    return args;
  }

  /// The reverse of [split]: arguments with spaces or quotes are quoted.
  static String join(List<String> args) => [
    for (final a in args)
      a.isEmpty || a.contains(RegExp(r'''[\s"']'''))
          ? '"${a.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"'
          : a,
  ].join(' ');
}
