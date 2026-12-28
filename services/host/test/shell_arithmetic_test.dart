import 'package:codefusion_host/src/permissions/shell_command_parser.dart';
import 'package:test/test.dart';

bool _opaque(String script) => ShellCommandParser.parse(script).opaque;

void main() {
  test('a counter that only holds numbers can be checked', () {
    for (final c in [
      r'echo $((1+2))',
      r'i=0; for U in $(head -3 u.txt); do i=$((i+1)); echo "a$i"; done',
      r'i=0; echo "$((i + 1))"',
      r'n="3"; echo $(($n*2))',
      r'for i in 1 2 3; do echo $((i*10)); done',
      r'for i in {1..5}; do echo $((i-1)); done',
      r'for i in $(seq 1 9); do echo $((i%2)); done',
      r'i=0; j=2; i=$((i+j)); j=$((i-1)); grep -i x a',
      r'i=1; printf "%s\n" $((i+1))',
      r'i=1; echo `echo $((i+1))`',
    ]) {
      expect(_opaque(c), isFalse, reason: c);
    }
  });

  test('a value that may not be a number still asks', () {
    for (final c in [
      r'echo $((x+1))',
      r'x=$(curl u); echo $((x+1))',
      r"x='a[$(id)]'; echo $((x+1))",
      r"x=0; x='a[$(id)]'; echo $((x+1))",
      r'x=1$(id); echo $((x+1))',
      r'x=1$y; echo $((x+1))',
      r'x=0; x+=$y; echo $((x+1))',
      r'x=0; y=$z; x=$((y)); echo $((x+1))',
      r'x=0; read x < f; echo $((x+1))',
      r'x=0; "read" x < f; echo $((x+1))',
      r'x=0; read -rx < f; echo $((x+1))',
      r'x=0; cat f | while read x; do echo $((x+1)); done',
      r'x=0; printf -v x %s "$y"; echo $((x+1))',
      r'x=0; printf "-vx" %s "$y"; echo $((x+1))',
      r'x=0; printf \-vx %s "$y"; echo $((x+1))',
      r'x=0; printf $F x; echo $((x+1))',
      r'x=0; eval "$y"; echo $((x+1))',
      r'x=0; . ./f; echo $((x+1))',
      r'x=0; export x=$y; echo $((x+1))',
      'x=0; x\\\n=\$y; echo \$((x+1))',
      r'x=0; x[0]=$y; echo $((x+1))',
      r'echo ${x:=$y}; x=0; echo $((x+1))',
      r'x=0; for x in *; do echo $((x+1)); done',
      r'x=0; for x in 1 $y; do echo $((x+1)); done',
      r'x=0; for x in $(cat f); do echo $((x+1)); done',
      r'x=0; for x; do echo $((x+1)); done',
      r'x=0; echo $((a[$(id)]))',
      r'x=0; echo $((x + $(id)))',
      r'x=0; echo $((${x}+1))',
      r'x=0; echo `echo $((y+1))`',
    ]) {
      expect(_opaque(c), isTrue, reason: c);
    }
  });
}
