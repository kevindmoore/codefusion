import 'package:codefusion/features/conversation/permission_exact_rule_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a Unix path names its program', () {
    expect(PermissionExactRuleCard.programName('/usr/bin/git status'), 'git');
  });

  test('a Windows path names its program', () {
    expect(
      PermissionExactRuleCard.programName(r'C:\Tools\Git\bin\git.exe status'),
      'git.exe',
    );
  });

  test('a backslash elsewhere is a shell escape, not a separator', () {
    expect(PermissionExactRuleCard.programName(r'my\ tool arg'), r'my\');
  });
}
