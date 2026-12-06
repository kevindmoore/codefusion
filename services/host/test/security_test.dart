import 'dart:io';

import 'package:codefusion_host/src/host_log.dart';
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

  test('LogRedactor redacts JSON keys, URL and curl credentials, Basic auth '
      'and known token formats', () {
    final cases = {
      '{"api_key": "s3cr3t-json", "name": "x"}': 's3cr3t-json',
      '{"accessToken":"tok-in-json"}': 'tok-in-json',
      'curl -u alice:hunter2 https://x': 'hunter2',
      "curl --user 'bob:pa55word' https://x": 'pa55word',
      'git clone https://kevin:pat-abc123@github.com/x.git': 'pat-abc123',
      'Authorization: Basic dXNlcjpwYXNzd29yZA==': 'dXNlcjpwYXNzd29yZA',
      'token ghp_abcdefghijklmnopqrstuvwxyz0123456789': 'ghp_abcdefghij',
      'github_pat_11ABCDEFG0123456789_abcdefghijklmnop': 'github_pat_11',
      'key AKIAIOSFODNN7EXAMPLE used': 'AKIAIOSFODNN7EXAMPLE',
      'slack xoxb-1234567890-abcdefghij': 'xoxb-1234567890',
    };
    for (final MapEntry(key: raw, value: secret) in cases.entries) {
      expect(LogRedactor.redact(raw), isNot(contains(secret)), reason: raw);
    }
    expect(
      LogRedactor.redact('{"name": "x", "path": "/a"}'),
      '{"name": "x", "path": "/a"}',
    );
    expect(
      LogRedactor.redact('see https://github.com/x/y and -u flag'),
      'see https://github.com/x/y and -u flag',
    );
  });

  test('host.log is created owner-only', () {
    if (Platform.isWindows) return;
    final dir = Directory.systemTemp.createTempSync('cf-log-mode-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/host.log');
    HostLog(file.path).info('test', 'hello');
    expect(file.statSync().modeString(), 'rw-------');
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
