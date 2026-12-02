import 'package:codefusion_host/src/log_redactor.dart';
import 'package:test/test.dart';

void main() {
  test('LogRedactor redacts API keys, bearer tokens, and sensitive env assignments', () {
    const raw =
        'Authorization: Bearer abc.def.ghi OPENAI_API_KEY=secret12345 sk-proj-1234567890abcdef';
    final redacted = LogRedactor.redact(raw);

    expect(redacted, isNot(contains('abc.def.ghi')));
    expect(redacted, isNot(contains('secret12345')));
    expect(redacted, isNot(contains('1234567890abcdef')));
    expect(redacted, contains('Bearer [REDACTED]'));
    expect(redacted, contains('OPENAI_API_KEY=[REDACTED]'));
    expect(redacted, contains('[REDACTED_KEY]'));
  });

  test('LogRedactor redacts sensitive environment map entries', () {
    final env = LogRedactor.redactEnvironment({
      'PATH': '/usr/bin',
      'ANTHROPIC_API_KEY': 'sk-ant-12345',
      'GITHUB_TOKEN': 'ghp_99999',
    });
    expect(env['PATH'], '/usr/bin');
    expect(env['ANTHROPIC_API_KEY'], '[REDACTED]');
    expect(env['GITHUB_TOKEN'], '[REDACTED]');
  });
}
