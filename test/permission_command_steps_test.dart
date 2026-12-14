import 'package:codefusion/features/conversation/permission_exact_rule_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<String> steps(String c) => PermissionExactRuleCard.splitCommandSteps(c);
  List<String> newNames(String c, [List<String> allowed = const []]) =>
      PermissionExactRuleCard.newCommandNames(steps(c), allowed);

  group('a heredoc body is file text, not commands', () {
    // The command from the screenshot: `cat` writes a Dart file.
    const probe = '''
mkdir -p /tmp/claude-scratch/resp && cd /tmp/claude-scratch/resp && cat > probe.dart <<'EOF'
import 'dart:ffi';
import 'dart:io';
typedef _C = Int32 Function(Int32);
void main() {
  final pid = 1;
  print('has: \$pid');
  print('self=\$pid');
}
EOF
dart run probe.dart''';

    test('steps are the real commands only', () {
      expect(steps(probe), [
        'mkdir -p /tmp/claude-scratch/resp',
        '&& cd /tmp/claude-scratch/resp',
        "&& cat > probe.dart <<'EOF' … (8 lines of text) EOF",
        'dart run probe.dart',
      ]);
    });

    test('nothing in the file is offered as a command to allow', () {
      expect(newNames(probe, ['mkdir', 'cat']), ['dart']);
      expect(newNames(probe, ['mkdir', 'cat', 'dart']), isEmpty);
    });

    test('unquoted, <<- and multiple heredocs', () {
      expect(
        steps('cat <<EOF > a\nrm -rf /\nEOF\necho done'),
        ['cat <<EOF > a … (1 line of text) EOF', 'echo done'],
      );
      expect(
        steps('cat <<-END\n\tls; whoami\n\tEND\npwd'),
        ['cat <<-END … (1 line of text) END', 'pwd'],
      );
      expect(steps('cat <<A <<B\na\nA\nb1\nb2\nB\nls'), [
        'cat <<A <<B … (1 line of text) A … (2 lines of text) B',
        'ls',
      ]);
    });

    test('a here-string is not a heredoc', () {
      expect(steps('grep x <<< "a; b"\nls'), ['grep x <<< "a; b"', 'ls']);
    });
  });

  test('separators inside quotes, backticks and \$(...) do not split', () {
    expect(steps(r'echo "a; b && c" && ls'), ['echo "a; b && c"', '&& ls']);
    expect(steps(r'x=$(cd /tmp; ls | wc -l) && echo $x'), [
      r'x=$(cd /tmp; ls | wc -l)',
      r'&& echo $x',
    ]);
    expect(steps('echo `date; whoami`; pwd'), ['echo `date; whoami`', 'pwd']);
  });
}
