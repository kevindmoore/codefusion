import 'dart:typed_data';

import 'package:connectivity/src/noise/cipher_state.dart';
import 'package:connectivity/src/noise/noise_crypto.dart';
import 'package:connectivity/src/noise/noise_key_pair.dart';
import 'package:connectivity/src/noise/noise_protocol_error.dart';
import 'package:connectivity/src/noise/symmetric_state.dart';

/// `Noise_NK_25519_ChaChaPoly_SHA256` (Noise Protocol Framework rev. 34).
///
/// ```
/// NK:
///   <- s
///   ...
///   -> e, es
///   <- e, ee
/// ```
///
/// The responder (the Host) has a long-term static key the initiator (a
/// phone) already trusts from the QR code. Only the real Host can read
/// message 1 or answer it, and the ephemeral `ee` exchange gives every
/// session fresh keys, so a recorded session cannot be replayed or decrypted
/// later even if the Host's static key leaks.
///
/// The pattern runs token by token from its definition, so the test vectors
/// exercise the same code path as real connections. Ported from Paseo's
/// TypeScript implementation (Apache-2.0); see THIRD_PARTY_NOTICES.md.
class NoiseNkHandshake {
  NoiseNkHandshake._({
    required bool initiator,
    required List<int> prologue,
    required NoiseKeyPair? s,
    required Uint8List? rs,
    required this._e,
  }) : _initiator = initiator,
       _s = s,
       _rs = rs {
    _symmetric.mixHash(prologue);
    // Pre-message "<- s": the responder's static public key.
    _symmetric.mixHash(initiator ? rs! : s!.publicKey);
  }

  static const protocolName = 'Noise_NK_25519_ChaChaPoly_SHA256';

  /// Largest Noise message (handshake or transport), spec §3.
  static const maxMessageLength = 65535;

  static const _messages = [
    ['e', 'es'],
    ['e', 'ee'],
  ];

  /// The side that knows the responder's static public key up front.
  /// [ephemeral] is for test vectors only; real sessions make a fresh one.
  static Future<NoiseNkHandshake> initiator({
    required List<int> remoteStatic,
    required List<int> prologue,
    NoiseKeyPair? ephemeral,
  }) async {
    if (remoteStatic.length != noiseDhLength) {
      throw const NoiseProtocolError('remote static key must be 32 bytes');
    }
    return NoiseNkHandshake._(
      initiator: true,
      prologue: prologue,
      s: null,
      rs: Uint8List.fromList(remoteStatic),
      e: ephemeral ?? await NoiseKeyPair.generate(),
    );
  }

  /// The side that owns the static key. [ephemeral] is for test vectors only.
  static Future<NoiseNkHandshake> responder({
    required NoiseKeyPair localStatic,
    required List<int> prologue,
    NoiseKeyPair? ephemeral,
  }) async {
    return NoiseNkHandshake._(
      initiator: false,
      prologue: prologue,
      s: localStatic,
      rs: null,
      e: ephemeral ?? await NoiseKeyPair.generate(),
    );
  }

  final _symmetric = SymmetricState(protocolName);
  final bool _initiator;
  final NoiseKeyPair? _s;
  final Uint8List? _rs;
  final NoiseKeyPair _e;
  Uint8List? _re;
  int _index = 0;
  bool _split = false;

  bool get isComplete => _index >= _messages.length;

  Uint8List get handshakeHash => _symmetric.handshakeHash;

  /// Builds the next handshake message this side is due to send.
  Uint8List writeMessage(List<int> payload) {
    final builder = BytesBuilder(copy: false);
    for (final token in _nextTokens(writerIsInitiator: _initiator)) {
      switch (token) {
        case 'e':
          builder.add(_e.publicKey);
          _symmetric.mixHash(_e.publicKey);
        case 'es':
          _mixEs();
        case 'ee':
          _mixDh(_e, _re);
      }
    }
    builder.add(_symmetric.encryptAndHash(payload));
    final message = builder.takeBytes();
    if (message.length > maxMessageLength) {
      throw const NoiseProtocolError('handshake message too large');
    }
    _index += 1;
    return message;
  }

  /// Consumes the next handshake message this side is due to receive and
  /// returns its decrypted payload.
  Uint8List readMessage(List<int> message) {
    if (message.length > maxMessageLength) {
      throw const NoiseProtocolError('handshake message too large');
    }
    var offset = 0;
    for (final token in _nextTokens(writerIsInitiator: !_initiator)) {
      switch (token) {
        case 'e':
          if (message.length < offset + noiseDhLength) {
            throw const NoiseProtocolError('handshake message truncated');
          }
          _re = Uint8List.fromList(
            message.sublist(offset, offset + noiseDhLength),
          );
          offset += noiseDhLength;
          _symmetric.mixHash(_re!);
        case 'es':
          _mixEs();
        case 'ee':
          _mixDh(_e, _re);
      }
    }
    final payload = _symmetric.decryptAndHash(message.sublist(offset));
    _index += 1;
    return payload;
  }

  /// Transport keys oriented for this side. Ends the handshake and wipes the
  /// ephemeral private key.
  ({CipherState send, CipherState receive}) split() {
    if (!isComplete) throw const NoiseProtocolError('handshake incomplete');
    if (_split) throw const NoiseProtocolError('handshake already split');
    _split = true;
    final (c1, c2) = _symmetric.split();
    _e.destroy();
    return _initiator ? (send: c1, receive: c2) : (send: c2, receive: c1);
  }

  List<String> _nextTokens({required bool writerIsInitiator}) {
    if (isComplete || _split) {
      throw const NoiseProtocolError('handshake already complete');
    }
    if ((_index.isEven) != writerIsInitiator) {
      throw const NoiseProtocolError('handshake message out of turn');
    }
    return _messages[_index];
  }

  /// `es`: the initiator's ephemeral with the responder's static key.
  void _mixEs() {
    if (_initiator) {
      _mixDh(_e, _rs);
    } else {
      _mixDh(_s!, _re);
    }
  }

  void _mixDh(NoiseKeyPair local, Uint8List? remote) {
    if (remote == null) throw const NoiseProtocolError('missing DH key');
    final shared = noiseDh(
      localSecret: local.secretKey,
      localPublic: local.publicKey,
      remotePublic: remote,
    );
    _symmetric.mixKey(shared);
    shared.fillRange(0, shared.length, 0);
  }
}
