import 'dart:async';
import 'dart:io';

import 'package:connectivity/connectivity.dart';
import 'package:connectivity/io.dart';
import 'package:test/test.dart';

/// A masked client frame header for [length] payload bytes.
List<int> _header(int length, {bool fin = true, int opcode = 2}) {
  final first = (fin ? 0x80 : 0) | opcode;
  final mask = [1, 2, 3, 4];
  if (length < 126) return [first, 0x80 | length, ...mask];
  if (length < 65536) {
    return [first, 0x80 | 126, length >> 8, length & 0xff, ...mask];
  }
  return [
    first,
    0x80 | 127,
    for (var s = 56; s >= 0; s -= 8) (length >> s) & 0xff,
    ...mask,
  ];
}

Future<(List<int>, Object?)> _run(
  List<List<int>> chunks, {
  int maxFrame = 1000,
  int? maxMessage,
}) async {
  final out = <int>[];
  Object? error;
  final done = Completer<void>();
  Stream<List<int>>.fromIterable(chunks)
      .transform(
        WebSocketFrameLimiter(
          maxFrameBytes: maxFrame,
          maxMessageBytes: maxMessage,
        ),
      )
      .listen(
        out.addAll,
        onError: (Object e) => error = e,
        onDone: done.complete,
      );
  await done.future;
  return (out, error);
}

void main() {
  group('WebSocketFrameLimiter', () {
    test('passes frames within the limit through unchanged', () async {
      final frame = [..._header(300), ...List.filled(300, 7)];
      final ping = [..._header(0, opcode: 9)];
      // Split across chunks, including inside the header.
      final (out, error) = await _run([
        frame.sublist(0, 3),
        frame.sublist(3, 100),
        [...frame.sublist(100), ...ping],
      ]);
      expect(error, isNull);
      expect(out, [...frame, ...ping]);
    });

    test('stops at the header of an oversized frame', () async {
      final (out, error) = await _run([
        [..._header(1 << 32), 1, 2, 3],
      ]);
      expect(error, isA<WebSocketFrameTooLarge>());
      expect(out, isEmpty, reason: 'no payload of it is passed on');
    });

    test('limits a message split into many small frames', () async {
      final (_, error) = await _run([
        for (var i = 0; i < 5; i++)
          [
            ..._header(400, fin: false, opcode: i == 0 ? 2 : 0),
            ...List.filled(400, 1),
          ],
      ], maxMessage: 1000);
      expect(error, isA<WebSocketFrameTooLarge>());
    });
  });

  group('BeaconBoard.readCapped', () {
    test('reads a normal response', () async {
      expect(
        await BeaconBoard.readCapped(Stream.value('{"a":1}'.codeUnits)),
        '{"a":1}',
      );
    });

    test('refuses a response over the cap', () async {
      final flood = Stream.fromIterable(
        List.generate(20, (_) => List.filled(1024, 65)),
      );
      await expectLater(
        BeaconBoard.readCapped(flood, maxBytes: 10 * 1024),
        throwsA(isA<HttpException>()),
      );
    });
  });
}
