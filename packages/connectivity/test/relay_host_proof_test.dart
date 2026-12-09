import 'package:connectivity/connectivity.dart';
import 'package:test/test.dart';

void main() {
  late NoiseKeyPair host;
  late String id;

  setUp(() async {
    host = await NoiseKeyPair.generate();
    id = RelayHostProof.hostIdFor(host.publicKey);
  });

  test('the id is 22 base64url characters and fixed by the key', () async {
    expect(id, matches(RegExp(r'^[A-Za-z0-9_-]{22}$')));
    expect(RelayHostProof.hostIdFor(host.publicKey), id);
    final other = await NoiseKeyPair.generate();
    expect(RelayHostProof.hostIdFor(other.publicKey), isNot(id));
  });

  test('a proof from the key holder verifies', () async {
    final c = await RelayHostProof.newChallenge();
    final proof = RelayHostProof.respond(
      hostKey: host,
      hostId: id,
      relayPublicKey: c.key.publicKey,
      nonce: c.nonce,
    );
    expect(
      RelayHostProof.verify(
        relayKey: c.key,
        hostPublicKey: host.publicKey,
        hostId: id,
        nonce: c.nonce,
        proof: proof,
      ),
      isTrue,
    );
  });

  test('a proof made with another key, for another challenge or id, or '
      'garbage, fails', () async {
    final c = await RelayHostProof.newChallenge();
    final impostor = await NoiseKeyPair.generate();
    bool check(String? proof, {String? hostId, List<int>? nonce}) =>
        RelayHostProof.verify(
          relayKey: c.key,
          hostPublicKey: host.publicKey,
          hostId: hostId ?? id,
          nonce: nonce ?? c.nonce,
          proof: proof,
        );
    String answer(NoiseKeyPair key, {List<int>? nonce}) =>
        RelayHostProof.respond(
          hostKey: key,
          hostId: id,
          relayPublicKey: c.key.publicKey,
          nonce: nonce ?? c.nonce,
        );

    expect(check(answer(impostor)), isFalse);
    final replay = await RelayHostProof.newChallenge();
    expect(check(answer(host, nonce: replay.nonce)), isFalse);
    expect(
      check(answer(host), hostId: RelayHostProof.hostIdFor(impostor.publicKey)),
      isFalse,
    );
    expect(check(null), isFalse);
    expect(check('not-base64!'), isFalse);
    expect(check(RelayHostProof.encode(List<int>.filled(32, 0))), isFalse);
  });
}
