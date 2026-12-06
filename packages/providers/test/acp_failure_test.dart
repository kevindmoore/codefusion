import 'package:providers/providers.dart';
import 'package:test/test.dart';

void main() {
  test('a context window too small for OpenCode says how to fix it', () {
    final text = AcpProviderAdapter.describeFailure(
      StateError(
        '{"code":-32603,"message":"Internal error: The compaction request '
        'cannot be reduced further without losing the latest exchange or '
        'checkpoint","data":{"service":"session","errorName":'
        '"compaction.failed"}}',
      ),
    );
    expect(text, contains('context window is too small'));
    expect(text, contains('32768'));
  });

  test('other errors pass through', () {
    expect(
      AcpProviderAdapter.describeFailure(StateError('boom')),
      'Bad state: boom',
    );
  });
}
