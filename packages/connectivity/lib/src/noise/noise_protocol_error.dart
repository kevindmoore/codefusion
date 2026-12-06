/// A Noise handshake or transport failure. The connection that raised it
/// must be dropped: Noise has no way to resynchronize after an error.
class NoiseProtocolError implements Exception {
  const NoiseProtocolError(this.message);

  final String message;

  @override
  String toString() => 'NoiseProtocolError: $message';
}
