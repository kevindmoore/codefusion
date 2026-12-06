import 'dart:convert';

import 'package:codefusion/services/connect_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final hostKey = base64Url.encode(List.filled(32, 7)).replaceAll('=', '');

  test('a link survives encode and decode, including the token', () {
    final link = ConnectLink(
      uri: Uri.parse('wss://codefusion.example.com/ws'),
      token: 'abc123+/=&x y',
    );
    final back = ConnectLink.tryParse(link.encode())!;
    expect(back.uri, link.uri);
    expect(back.token, 'abc123+/=&x y');
    expect(back.hostKey, isNull);
    expect(back.alternates, isEmpty);
  });

  test('https addresses are turned into wss', () {
    final back = ConnectLink.tryParse(
      'codefusion://connect?url=https%3A%2F%2Fhost.example.com&token=t',
    )!;
    expect(back.uri.scheme, 'wss');
  });

  test('a link without a token still reads', () {
    final back = ConnectLink.tryParse(
      ConnectLink(uri: Uri.parse('wss://h.example.com')).encode(),
    )!;
    expect(back.token, isNull);
  });

  test('a keyed link allows a Wi-Fi address and keeps the relay', () {
    final link = ConnectLink(
      uri: Uri.parse('ws://192.168.1.20:7421'),
      token: 'tok',
      hostKey: hostKey,
      alternates: [
        Uri.parse(
          'wss://relay.example.com/v1/client?id=abcdefghijklmnopqrstuv',
        ),
      ],
    );
    final back = ConnectLink.tryParse(link.encode())!;
    expect(back.uri.toString(), 'ws://192.168.1.20:7421');
    expect(back.hostKey, hostKey);
    expect(back.token, 'tok');
    expect(
      back.alternates.single.toString(),
      link.alternates.single.toString(),
    );
  });

  test('refuses anything that is not a safe CodeFusion link', () {
    // Unencrypted address on another machine, with no Host key.
    expect(
      ConnectLink.tryParse(
        'codefusion://connect?url=ws%3A%2F%2F10.0.0.13%3A7420',
      ),
      isNull,
    );
    // A malformed key is refused, not ignored (which would drop encryption).
    expect(
      ConnectLink.tryParse(
        'codefusion://connect?url=ws%3A%2F%2F10.0.0.13%3A7421&key=short',
      ),
      isNull,
    );
    // Other apps' QR codes and the old pairing links.
    expect(ConnectLink.tryParse('https://example.com'), isNull);
    expect(ConnectLink.tryParse('codefusion://pair#offer=abc'), isNull);
    expect(ConnectLink.tryParse('codefusion://connect'), isNull);
    expect(ConnectLink.tryParse('not a url'), isNull);
  });
}
