/// The router could not produce a usable decision; the turn falls back.
class RouterUnavailable implements Exception {
  RouterUnavailable(this.message);

  /// Short, user-facing reason shown in the routing line.
  final String message;

  @override
  String toString() => message;
}
