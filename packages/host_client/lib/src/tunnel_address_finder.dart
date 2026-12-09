import 'package:connectivity/connectivity.dart';

/// Finds a paired Host's current tunnel address from the sealed posts it
/// leaves on the beacon board (see [TunnelBeacon]).
///
/// Used as [HostClient.discoverUri]: when the saved addresses stop
/// answering, the free tunnel has probably restarted under a new name.
class TunnelAddressFinder {
  TunnelAddressFinder({required this.accessToken, BeaconBoard? board})
    : board = board ?? BeaconBoard();

  /// The Host access token from the QR code; the posts are sealed with it.
  final String accessToken;
  final BeaconBoard board;

  /// The newest address the Host posted, or `null` when there is none that
  /// opens with [accessToken].
  Future<Uri?> find() async {
    // Only posts that open with the token are collected: anyone can post
    // to the topic, and junk must not crowd out the Host's address.
    final posts = await board.messages(
      TunnelBeacon.topic(accessToken),
      keep: (post) => TunnelBeacon.open(post, accessToken) != null,
    );
    ({Uri address, DateTime publishedAt})? newest;
    for (final post in posts) {
      final opened = TunnelBeacon.open(post, accessToken);
      if (opened == null) continue;
      if (newest == null || opened.publishedAt.isAfter(newest.publishedAt)) {
        newest = opened;
      }
    }
    return newest?.address;
  }
}
