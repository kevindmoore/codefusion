import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/remote/tunnel_beacon_publisher.dart';
import 'package:connectivity/connectivity.dart';
import 'package:test/test.dart';

void main() {
  const token = 'host-token-0123456789abcdef';
  final a = Uri.parse('wss://first-name.trycloudflare.com');
  final b = Uri.parse('wss://second-name.trycloudflare.com');

  late List<String> bodies;
  late int failuresLeft;
  late TunnelBeaconPublisher publisher;

  setUp(() {
    bodies = [];
    failuresLeft = 0;
    publisher = TunnelBeaconPublisher(
      secret: token,
      log: HostLog.none(),
      republishEvery: const Duration(milliseconds: 80),
      retryAfter: const Duration(milliseconds: 20),
      board: BeaconBoard(
        transport: (method, uri, {body}) async {
          if (failuresLeft > 0) {
            failuresLeft--;
            return (status: 503, body: '');
          }
          bodies.add(body!);
          return (status: 200, body: '');
        },
      ),
    );
  });

  tearDown(() => publisher.stop());

  Uri opened(String body) => TunnelBeacon.open(body, token)!.address;

  Future<void> settle([int ms = 10]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  test('posts each new address once, not a repeat of the same one', () async {
    publisher.addressChanged(a);
    publisher.addressChanged(a);
    await settle();
    expect(bodies.map(opened), [a]);
    publisher.addressChanged(b);
    await settle();
    expect(bodies.map(opened), [a, b]);
    expect(publisher.lastPublished, b);
  });

  test('posts again while the tunnel stays up', () async {
    publisher.addressChanged(a);
    await settle(200);
    expect(bodies.length, greaterThanOrEqualTo(2));
    expect(bodies.map(opened).toSet(), {a});
  });

  test('retries a failed post soon', () async {
    failuresLeft = 2;
    publisher.addressChanged(a);
    await settle(70);
    expect(bodies.map(opened), [a]);
  });

  test('stops posting when the tunnel stops', () async {
    publisher.addressChanged(a);
    await settle();
    publisher.stop();
    final count = bodies.length;
    await settle(200);
    expect(bodies.length, count);
  });
}
