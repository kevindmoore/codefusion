import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity/src/noise/cipher_state.dart';
import 'package:connectivity/src/noise/noise_crypto.dart';
import 'package:connectivity/src/noise/noise_nk_handshake.dart';
import 'package:connectivity/src/noise/noise_protocol_error.dart';

/// Turns application text messages into encrypted WebSocket frames and back.
///
/// Every frame on a secure connection is binary and starts with a kind byte:
///
/// ```
/// 0x01 hello   Noise message 1 (phone -> Host)
/// 0x02 ready   Noise message 2 (Host -> phone)
/// 0x03 record  one Noise transport message: ciphertext of flags || data
/// ```
///
/// A Noise message holds at most 64 KiB, so a longer text message is split
/// into several records. Flag bit 0 marks the last one. The flags are inside
/// the ciphertext, and each record uses the next nonce, so records cannot be
/// dropped, reordered, replayed or cut short without failing authentication.
class SecureRecordCodec {
  SecureRecordCodec({
    required this._send,
    required this._receive,
    this.maxMessageBytes = defaultMaxMessageBytes,
  });

  static const kindHello = 0x01;
  static const kindReady = 0x02;
  static const kindRecord = 0x03;

  static const _flagFinal = 0x01;

  /// Largest application message accepted; a peer sending more is dropped.
  static const defaultMaxMessageBytes = 32 * 1024 * 1024;

  /// Data bytes per record: the Noise limit minus the tag and flags byte.
  static const maxChunkData =
      NoiseNkHandshake.maxMessageLength - noiseTagLength - 1;

  final CipherState _send;
  final CipherState _receive;

  /// Can be raised once the peer is trusted: the Host starts a phone
  /// session at a few KB and lifts it after the access token checks out.
  int maxMessageBytes;
  final _partial = BytesBuilder(copy: false);

  /// Prefixes a frame body with its kind byte.
  static Uint8List frame(int kind, List<int> body) => Uint8List(body.length + 1)
    ..[0] = kind
    ..setAll(1, body);

  /// Encrypts [text] into one or more record frames, in send order.
  List<Uint8List> seal(String text) {
    final data = utf8.encode(text);
    if (data.length > maxMessageBytes) {
      throw const NoiseProtocolError('message too large');
    }
    final frames = <Uint8List>[];
    var offset = 0;
    do {
      final end = (offset + maxChunkData).clamp(0, data.length);
      final isFinal = end == data.length;
      final chunk = Uint8List(end - offset + 1)
        ..[0] = isFinal ? _flagFinal : 0
        ..setAll(1, data.sublist(offset, end));
      frames.add(frame(kindRecord, _send.encryptWithAd(const [], chunk)));
      offset = end;
    } while (offset < data.length);
    return frames;
  }

  /// Decrypts one record frame. Returns the whole text message once its
  /// last record arrives, or `null` while more records are expected.
  String? open(List<int> frame) {
    if (frame.isEmpty || frame[0] != kindRecord) {
      throw const NoiseProtocolError('unexpected frame kind');
    }
    if (frame.length - 1 > NoiseNkHandshake.maxMessageLength) {
      throw const NoiseProtocolError('record too large');
    }
    final chunk = _receive.decryptWithAd(const [], frame.sublist(1));
    if (chunk.isEmpty) throw const NoiseProtocolError('empty record');
    final flags = chunk[0];
    if (flags & ~_flagFinal != 0) {
      throw const NoiseProtocolError('reserved record flags set');
    }
    final isFinal = flags & _flagFinal != 0;
    final data = chunk.sublist(1);
    // A record before the last must be full, so a message has exactly one
    // valid split and a peer cannot inflate it with tiny records.
    if (!isFinal && data.length != maxChunkData) {
      throw const NoiseProtocolError('short non-final record');
    }
    if (_partial.length + data.length > maxMessageBytes) {
      throw const NoiseProtocolError('message too large');
    }
    _partial.add(data);
    if (!isFinal) return null;
    try {
      return utf8.decode(_partial.takeBytes());
    } on FormatException {
      throw const NoiseProtocolError('record is not UTF-8 text');
    }
  }

  /// Wipes both directions' keys; later [seal] or [open] calls throw.
  void destroy() {
    _send.destroy();
    _receive.destroy();
    _partial.clear();
  }
}
