import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:async/async.dart';
import 'package:codefusion_relay/codefusion_relay.dart';
import 'package:connectivity/connectivity.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const _wait = Duration(seconds: 5);

/// The key behind each id [newHostId] made, for [connectControl].
final _hostKeys = <String, NoiseKeyPair>{};

/// A fresh Host id, derived from a new Host key (kept for [connectControl]).
Future<String> newHostId() async {
  final key = await NoiseKeyPair.generate();
  final id = RelayHostProof.hostIdFor(key.publicKey);
  _hostKeys[id] = key;
  return id;
}

/// The public key behind [id], base64url.
String hostKeyText(String id) => RelayHostProof.encode(_hostKeys[id]!.publicKey);

/// Opens a control socket without answering the challenge.
Future<Peer> connectUnproven(RelayServer relay, String id) =>
    connect(relay, 'v1/host?id=$id&key=${hostKeyText(id)}');

/// Reads the relay's challenge and answers it with [key].
Future<void> answerChallenge(Peer control, String id, NoiseKeyPair key) async {
  final challenge =
      jsonDecode(await control.next() as String) as Map<String, Object?>;
  expect(challenge['type'], 'challenge');
  control.send(
    jsonEncode({
      'type': 'proof',
      'mac': RelayHostProof.respond(
        hostKey: key,
        hostId: id,
        relayPublicKey: RelayHostProof.decode(challenge['key'] as String)!,
        nonce: RelayHostProof.decode(
          challenge['nonce'] as String,
          length: RelayHostProof.nonceLength,
        )!,
      ),
    }),
  );
}

/// One test-side WebSocket with a queue of what it received.
class Peer {
  Peer(this.channel) : _queue = StreamQueue<dynamic>(channel.stream);

  final WebSocketChannel channel;
  final StreamQueue<dynamic> _queue;

  void send(Object data) => channel.sink.add(data);

  Future<dynamic> next() => _queue.next.timeout(_wait);

  /// Waits until the socket closes and returns the close code it got.
  Future<int?> closed() async {
    while (await _queue.hasNext.timeout(_wait)) {
      try {
        await _queue.next;
      } catch (_) {
        // An abnormal close surfaces as an error before the end.
      }
    }
    return channel.closeCode;
  }

  Future<void> close([int? code, String? reason]) =>
      channel.sink.close(code, reason);
}

Uri relayUri(RelayServer relay, String pathAndQuery) =>
    Uri.parse('ws://127.0.0.1:${relay.port}/$pathAndQuery');

Future<Peer> connect(RelayServer relay, String pathAndQuery) async {
  final channel = WebSocketChannel.connect(relayUri(relay, pathAndQuery));
  await channel.ready.timeout(_wait);
  return Peer(channel);
}

/// A control socket that has proven its key, past the `registered` notice
/// (unless the relay refuses it, which [Peer.closed] then shows).
Future<Peer> connectControl(RelayServer relay, String id) async {
  final control = await connectUnproven(relay, id);
  await answerChallenge(control, id, _hostKeys[id]!);
  try {
    final notice =
        jsonDecode(await control.next() as String) as Map<String, Object?>;
    expect(notice['type'], 'registered');
  } on StateError {
    // Closed instead (for example, relay full).
  }
  return control;
}

Future<Peer> connectPhone(RelayServer relay, String id) =>
    connect(relay, 'v1/client?id=$id');

Future<Peer> connectData(RelayServer relay, String id, String sid) =>
    connect(relay, 'v1/host/session?id=$id&sid=$sid');

/// Performs the WebSocket upgrade over a plain TCP socket and returns it,
/// so a test can drop the connection without sending a close frame.
Future<Socket> rawUpgrade(RelayServer relay, String pathAndQuery) async {
  final socket = await Socket.connect('127.0.0.1', relay.port);
  final rng = Random.secure();
  final key = base64.encode(List<int>.generate(16, (_) => rng.nextInt(256)));
  socket.write(
    'GET /$pathAndQuery HTTP/1.1\r\n'
    'Host: 127.0.0.1:${relay.port}\r\n'
    'Upgrade: websocket\r\n'
    'Connection: Upgrade\r\n'
    'Sec-WebSocket-Key: $key\r\n'
    'Sec-WebSocket-Version: 13\r\n\r\n',
  );
  final response = StringBuffer();
  final upgraded = Completer<void>();
  socket.listen(
    (bytes) {
      if (upgraded.isCompleted) return;
      response.write(latin1.decode(bytes));
      if (response.toString().contains('\r\n\r\n')) upgraded.complete();
    },
    onError: (Object _) {},
    onDone: () {
      if (!upgraded.isCompleted) upgraded.completeError('closed early');
    },
  );
  await upgraded.future.timeout(_wait);
  expect(response.toString(), startsWith('HTTP/1.1 101'));
  return socket;
}

/// Reads the next control notice and returns its session id.
Future<String> nextSessionId(Peer control) async {
  final notice =
      jsonDecode(await control.next() as String) as Map<String, Object?>;
  expect(notice['type'], 'session');
  return notice['sid'] as String;
}

/// Polls [condition] until it holds, for state the relay updates after a
/// socket closes.
Future<void> eventually(bool Function() condition) async {
  final deadline = DateTime.now().add(_wait);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('condition not met within $_wait');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
