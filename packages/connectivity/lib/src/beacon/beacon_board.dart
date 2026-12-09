import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Sends one HTTP request and returns the status and body.
typedef BeaconTransport = Future<({int status, String body})> Function(
  String method,
  Uri uri, {
  String? body,
});

/// The public message board [TunnelBeacon] posts go to: an ntfy server
/// (`https://ntfy.sh` by default; anyone can run their own). It needs no
/// account. Posts are kept for hours, which is why the Host posts again
/// while its tunnel stays up.
class BeaconBoard {
  BeaconBoard({Uri? base, BeaconTransport? transport})
    : base = base ?? defaultBase,
      _send = transport ?? _httpSend,
      _custom = transport != null;

  static final defaultBase = Uri.parse('https://ntfy.sh');

  /// How far back a read looks (ntfy's `since=`). The Host posts again
  /// every 4 hours and ntfy.sh keeps posts for about 12, so this covers
  /// every post still there, and nothing older is downloaded.
  static const recentWindow = '13h';

  /// Most of a board response scanned. Anyone can post to a public topic;
  /// a flood is read only this far, and only the posts [messages] is told
  /// to keep are held in memory, so junk can't push a real post out.
  static const maxScanBytes = 16 * 1024 * 1024;

  /// Most posts [messages] returns; the newest are kept.
  static const maxKept = 64;

  final Uri base;
  final BeaconTransport _send;

  /// A transport was passed in (tests): reads go through it too, instead
  /// of the streaming HTTP read.
  final bool _custom;

  Uri _topicUri(String topic, [String suffix = '']) => base.replace(
    path: '${base.path.replaceAll(RegExp(r'/$'), '')}/$topic$suffix',
  );

  /// Posts [message] under [topic]; throws when the board refuses it.
  Future<void> publish(String topic, String message) async {
    final res = await _send('POST', _topicUri(topic), body: message);
    _check(res.status);
  }

  /// The posts from the last [recentWindow] under [topic], oldest first.
  /// With [keep], only posts it accepts are collected (the reader passes
  /// "opens with my key"), so a topic flooded with junk still yields the
  /// real post.
  Future<List<String>> messages(
    String topic, {
    bool Function(String message)? keep,
  }) async {
    final uri = _topicUri(
      topic,
      '/json',
    ).replace(queryParameters: {'poll': '1', 'since': recentWindow});
    if (_custom) {
      final res = await _send('GET', uri);
      _check(res.status);
      return collectMessages(Stream.value(utf8.encode(res.body)), keep: keep);
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.openUrl('GET', uri);
      final res = await req.close().timeout(const Duration(seconds: 15));
      _check(res.statusCode);
      return await collectMessages(
        res,
        keep: keep,
      ).timeout(const Duration(seconds: 30));
    } finally {
      client.close(force: true);
    }
  }

  /// Reads ntfy's JSON lines from [bytes]: the `message` posts [keep]
  /// accepts (all when `null`), at most [maxKept] (the newest), oldest
  /// first. Stops quietly after [maxBytes]; what was kept so far stands.
  static Future<List<String>> collectMessages(
    Stream<List<int>> bytes, {
    bool Function(String message)? keep,
    int maxBytes = maxScanBytes,
  }) async {
    var seen = 0;
    final out = <String>[];
    final lines = bytes
        .takeWhile((chunk) => (seen += chunk.length) <= maxBytes)
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter());
    await for (final line in lines) {
      if (line.trim().isEmpty) continue;
      try {
        final json = jsonDecode(line);
        if (json is! Map || json['event'] != 'message') continue;
        final message = json['message'];
        if (message is! String || !(keep?.call(message) ?? true)) continue;
        out.add(message);
        if (out.length > maxKept) out.removeAt(0);
      } on FormatException {
        // Skip a line the board garbled; the rest may still be good.
      }
    }
    return out;
  }

  static void _check(int status) {
    if (status < 200 || status >= 300) {
      throw HttpException('Beacon board answered $status');
    }
  }

  static Future<({int status, String body})> _httpSend(
    String method,
    Uri uri, {
    String? body,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.openUrl(method, uri);
      if (body != null) {
        req.headers.contentType = ContentType.text;
        req.write(body);
      }
      final res = await req.close().timeout(const Duration(seconds: 15));
      final text = await readCapped(res).timeout(const Duration(seconds: 15));
      return (status: res.statusCode, body: text);
    } finally {
      client.close(force: true);
    }
  }

  /// Largest board response read; anyone can post to a public topic, so a
  /// flood must not be read into memory without end.
  static const maxResponseBytes = 1024 * 1024;

  /// Reads [bytes] as UTF-8, failing once more than [maxBytes] arrive.
  static Future<String> readCapped(
    Stream<List<int>> bytes, {
    int maxBytes = maxResponseBytes,
  }) async {
    final buf = BytesBuilder(copy: false);
    await for (final chunk in bytes) {
      if (buf.length + chunk.length > maxBytes) {
        throw const HttpException('Beacon board response too large');
      }
      buf.add(chunk);
    }
    return utf8.decode(buf.takeBytes(), allowMalformed: true);
  }
}
