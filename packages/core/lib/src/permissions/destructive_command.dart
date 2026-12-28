/// The protected rule against wiping the disk. Its `*` also matches every
/// absolute path, `/tmp/x` included, so the Host decides it (temporary files
/// are fine, the rest is refused) rather than each provider.
const removeBelowRootRule = 'Bash(rm -rf /*)';

/// Whether a shell [command] runs `rm` with both recursive and force flags
/// (`rm -rf`, `rm -fr`, `rm -r -f`, `rm --recursive --force`, `sudo rm -Rf`,
/// `xargs rm -rf`, `find … -exec rm -rf`, `sh -c "rm -rf x"`), anywhere in
/// a chain of commands. Danger mode never approves these on its own.
bool isForcedRecursiveRemove(String command) {
  // Each part of `a && b; c | d & e`, `$(…)` or a backtick runs on its own.
  // A `\` at the end of a line joins it to the next, and the `&` of `2>&1`
  // or `&>file` separates nothing.
  final segments = command
      .replaceAll(RegExp(r'\\\r?\n'), '')
      .split(RegExp(r'&&|\|\||[;|\n`]|(?<![<>])&(?!>)|\$\(|\('));
  for (final segment in segments) {
    final tokens = [
      for (final t in segment.trim().split(RegExp(r'\s+')))
        if (_unquote(t).isNotEmpty) _unquote(t),
    ];
    for (var i = 0; i < tokens.length; i++) {
      if (_basename(tokens[i]) != 'rm') continue;
      var recursive = false;
      var force = false;
      for (final flag in tokens.skip(i + 1)) {
        if (flag == '--') break;
        if (!flag.startsWith('-')) continue;
        if (flag == '--recursive') {
          recursive = true;
        } else if (flag == '--force') {
          force = true;
        } else if (!flag.startsWith('--')) {
          final letters = flag.substring(1);
          if (letters.contains('r') || letters.contains('R')) recursive = true;
          if (letters.contains('f')) force = true;
        }
      }
      if (recursive && force) return true;
    }
  }
  return false;
}

String _unquote(String token) => token.replaceAll(RegExp('["\'\\\\]'), '');

String _basename(String token) {
  final slash = token.lastIndexOf('/');
  return slash < 0 ? token : token.substring(slash + 1);
}
