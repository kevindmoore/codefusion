import 'dart:math';

/// A message waiting in a conversation's queue. [id] goes to the Host with
/// it, so a resend after a dropped connection is recognised and not run a
/// second time.
class QueuedMessage {
  QueuedMessage(this.text, {String? id}) : id = id ?? newId();

  final String id;
  final String text;

  static final _random = Random();

  /// Unique across this app's sends and other apps on the same Host.
  static String newId() =>
      'cm-${DateTime.now().microsecondsSinceEpoch}-'
      '${_random.nextInt(1 << 32).toRadixString(36)}';
}
