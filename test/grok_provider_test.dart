import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/home/state/conversation_error.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

ConversationError _error(String message) => ConversationError(
  id: 'e',
  conversationId: 'c',
  title: 'Failed',
  message: message,
  createdAt: DateTime(2026),
);

void main() {
  test('Grok is offered with its models', () {
    expect(ProviderKind.grok.displayName, 'Grok');
    expect(ProviderKind.grok.fallbackModels.first.id, 'grok-4.7');
  });

  test('a signed-out Grok offers its login command', () {
    final error = _error('Grok is not signed in. Run `grok login`.');
    expect(error.authLoginCommandFor(ProviderKind.grok), 'grok login');
  });

  test('a missing Grok plan is not treated as a sign-in problem', () {
    final error = _error(
      'xAI refused the turn, saying the account is out of credits or '
      'has no subscription. If https://grok.com/?_s=usage shows usage '
      'left, this is a fault at xAI: send the message again. Otherwise '
      'run `grok login` with the account that has the plan.',
    );
    expect(error.authLoginCommandFor(ProviderKind.grok), isNull);
  });
}
