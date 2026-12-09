import 'dart:async';

import 'package:codefusion/features/home/state/host_reconnector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';

/// A client whose connection the test drops and whose reconnects fail a
/// set number of times first.
class _FlakyClient extends HostClient {
  _FlakyClient() : super(Uri.parse('ws://127.0.0.1:1/ws'));

  final _lost = StreamController<void>.broadcast();
  bool connected = true;
  int failuresLeft = 0;
  int attempts = 0;

  void drop() {
    connected = false;
    _lost.add(null);
  }

  @override
  Stream<void> get connectionLost => _lost.stream;

  @override
  bool get isConnected => connected;

  /// False: the socket looks open but died while the phone slept.
  bool alive = true;
  bool? lastResume;

  @override
  Future<bool> checkAlive({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (!connected) return false;
    if (!alive) drop();
    return alive;
  }

  @override
  Future<void> connect({bool resumeEvents = false}) async {
    attempts++;
    lastResume = resumeEvents;
    if (failuresLeft > 0) {
      failuresLeft--;
      throw StateError('Host not up yet');
    }
    connected = true;
  }
}

void main() {
  const fast = [Duration(milliseconds: 10), Duration(milliseconds: 20)];

  test('a dropped connection is noticed and restored by itself', () async {
    final client = _FlakyClient()..failuresLeft = 2;
    var lost = 0;
    var restored = 0;
    final r = HostReconnector(
      client: client,
      onLost: () => lost++,
      onRestored: () async => restored++,
      delays: fast,
    )..watch();

    client.drop();
    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(lost, 1);
    expect(client.attempts, 3); // two failures, then success
    expect(client.isConnected, isTrue);
    expect(restored, 1);
    r.dispose();
  });

  test('coming back to the app reconnects at once', () async {
    final client = _FlakyClient();
    var restored = 0;
    final r = HostReconnector(
      client: client,
      onLost: () {},
      onRestored: () async => restored++,
      delays: const [Duration(hours: 1)],
    )..watch();

    client.drop();
    await r.reconnectNow();

    expect(client.isConnected, isTrue);
    expect(restored, 1);
    r.dispose();
  });

  test(
    'a socket that died while asleep is replaced on resume, with replay',
    () async {
      final client = _FlakyClient()..alive = false;
      var restored = 0;
      final r = HostReconnector(
        client: client,
        onLost: () {},
        onRestored: () async => restored++,
        delays: const [Duration(hours: 1)],
      )..watch();

      await r.reconnectNow();

      expect(client.attempts, 1);
      expect(client.lastResume, isTrue);
      expect(restored, 1);
      r.dispose();
    },
  );

  test('nothing happens while connected', () async {
    final client = _FlakyClient();
    final r = HostReconnector(
      client: client,
      onLost: () {},
      onRestored: () async {},
      delays: fast,
    )..watch();

    await r.reconnectNow();

    expect(client.attempts, 0);
    r.dispose();
  });
}
