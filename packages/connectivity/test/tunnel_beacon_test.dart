import 'dart:convert';

import 'package:connectivity/connectivity.dart';
import 'package:test/test.dart';

void main() {
  const token = 'host-token-0123456789abcdef';
  final address = Uri.parse('wss://quiet-wolf-demo.trycloudflare.com');

  group('TunnelBeacon', () {
    test('a sealed address opens with the same token', () {
      final at = DateTime.fromMillisecondsSinceEpoch(1800000000 * 1000);
      final opened = TunnelBeacon.open(
        TunnelBeacon.seal(address, token, at: at),
        token,
      )!;
      expect(opened.address, address);
      expect(opened.publishedAt, at);
    });

    test('hides the address and token from the board', () {
      final sealed = TunnelBeacon.seal(address, token);
      final topic = TunnelBeacon.topic(token);
      expect(sealed, isNot(contains('trycloudflare')));
      expect(
        utf8.decode(base64Url.decode(sealed), allowMalformed: true),
        isNot(contains('trycloudflare')),
      );
      expect(topic, matches(RegExp(r'^cf[0-9a-f]{38}$')));
      expect(topic, isNot(contains(token)));
      expect(TunnelBeacon.topic('other-token'), isNot(topic));
      // Fresh nonce each time.
      expect(TunnelBeacon.seal(address, token), isNot(sealed));
    });

    test('another token, a changed byte or junk does not open', () {
      final sealed = TunnelBeacon.seal(address, token);
      expect(TunnelBeacon.open(sealed, 'wrong-token'), isNull);
      final bytes = base64Url.decode(sealed);
      bytes[bytes.length - 20] ^= 1;
      expect(TunnelBeacon.open(base64Url.encode(bytes), token), isNull);
      expect(TunnelBeacon.open('not base64 !!', token), isNull);
      expect(TunnelBeacon.open('', token), isNull);
    });

    test('only a wss:// address is accepted', () {
      final plain = TunnelBeacon.seal(Uri.parse('ws://10.0.0.5:7421'), token);
      expect(TunnelBeacon.open(plain, token), isNull);
    });
  });

  group('BeaconBoard', () {
    test('posts to the topic and reads messages oldest first', () async {
      final calls = <({String method, Uri uri, String? body})>[];
      final board = BeaconBoard(
        transport: (method, uri, {body}) async {
          calls.add((method: method, uri: uri, body: body));
          if (method == 'GET') {
            return (
              status: 200,
              body: [
                jsonEncode({'event': 'open'}),
                jsonEncode({'event': 'message', 'message': 'one'}),
                'garbled{',
                jsonEncode({'event': 'keepalive'}),
                jsonEncode({'event': 'message', 'message': 'two'}),
                '',
              ].join('\n'),
            );
          }
          return (status: 200, body: '{}');
        },
      );
      await board.publish('cfabc', 'sealed');
      expect(calls.single.uri.toString(), 'https://ntfy.sh/cfabc');
      expect(calls.single.body, 'sealed');
      expect(await board.messages('cfabc'), ['one', 'two']);
      expect(calls.last.uri.path, '/cfabc/json');
      expect(calls.last.uri.queryParameters, {'poll': '1', 'since': '13h'});
    });

    test('a flooded topic still yields the post that opens', () async {
      final real = TunnelBeacon.seal(address, token);
      String line(String m) => jsonEncode({'event': 'message', 'message': m});
      final junk = TunnelBeacon.seal(address, 'attacker');
      final board = BeaconBoard(
        transport: (method, uri, {body}) async => (
          status: 200,
          body: [
            for (var i = 0; i < 3000; i++) line('$junk$i'),
            line(real),
            for (var i = 0; i < 3000; i++) line(junk),
          ].join('\n'),
        ),
      );
      final kept = await board.messages(
        'cfabc',
        keep: (m) => TunnelBeacon.open(m, token) != null,
      );
      expect(kept, [real]);
      // Without a filter only the newest posts are held.
      expect(await board.messages('cfabc'), hasLength(BeaconBoard.maxKept));
    });

    test('an oversized response stops reading instead of failing', () async {
      String line(String m) =>
          '${jsonEncode({'event': 'message', 'message': m})}\n';
      final chunks = Stream<List<int>>.fromIterable([
        utf8.encode(line('real')),
        for (var i = 0; i < 1000; i++) utf8.encode(line('x' * 100)),
      ]);
      final kept = await BeaconBoard.collectMessages(
        chunks,
        keep: (m) => m == 'real',
        maxBytes: 10 * 1024,
      );
      expect(kept, ['real']);
    });

    test('a refused request throws', () async {
      final board = BeaconBoard(
        transport: (method, uri, {body}) async => (status: 429, body: ''),
      );
      await expectLater(board.publish('t', 'x'), throwsA(anything));
      await expectLater(board.messages('t'), throwsA(anything));
    });
  });
}
