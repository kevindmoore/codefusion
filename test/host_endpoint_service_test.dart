import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// In-memory stand-in for the platform secure store. Overriding
/// [noSuchMethod] keeps it independent of the plugin's option parameters.
class _MemorySecureStorage implements FlutterSecureStorage {
  final Map<String, String> values = {};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final key = invocation.namedArguments[#key] as String?;
    switch (invocation.memberName) {
      case #read:
        return Future<String?>.value(values[key]);
      case #write:
        final value = invocation.namedArguments[#value] as String?;
        if (value == null) {
          values.remove(key);
        } else {
          values[key!] = value;
        }
        return Future<void>.value();
      case #delete:
        values.remove(key);
        return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  late _MemorySecureStorage secure;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    secure = _MemorySecureStorage();
  });

  test('parseWebSocketUri normalizes https, http, and bare hostnames', () {
    expect(
      HostEndpointService.parseWebSocketUri('https://cf.example.com')
          ?.toString(),
      'wss://cf.example.com',
    );
    expect(
      HostEndpointService.parseWebSocketUri('http://127.0.0.1:7420')
          ?.toString(),
      'ws://127.0.0.1:7420',
    );
    expect(
      HostEndpointService.parseWebSocketUri('cf.example.com')?.toString(),
      'wss://cf.example.com',
    );
    expect(HostEndpointService.parseWebSocketUri('   '), isNull);
  });

  test('parseWebSocketUri rejects unencrypted remote endpoints', () {
    expect(
      HostEndpointService.parseWebSocketUri('ws://203.0.113.5:7420'),
      isNull,
    );
    expect(
      HostEndpointService.parseWebSocketUri('http://cf.example.com'),
      isNull,
    );
    expect(
      HostEndpointService.parseWebSocketUri('ws://localhost:7420')?.toString(),
      'ws://localhost:7420',
    );
  });

  test('HostClient refuses to connect unencrypted to a remote host', () async {
    expect(
      HostClient.isSecureTransport(Uri.parse('ws://127.0.0.1:7420')),
      isTrue,
    );
    expect(
      HostClient.isSecureTransport(Uri.parse('wss://cf.example.com')),
      isTrue,
    );
    expect(
      HostClient.isSecureTransport(Uri.parse('ws://192.168.1.9:7420')),
      isFalse,
    );
    final client = HostClient(
      Uri.parse('ws://cf.example.com:7420'),
      accessToken: 'secret-token-0123456789',
    );
    await expectLater(client.connect(), throwsStateError);
    expect(client.isConnected, isFalse);
  });

  test('loadUri defaults to localhost and persists saved URI', () async {
    final service = HostEndpointService(secureStorage: secure);
    expect(
      (await service.loadUri()).toString(),
      HostEndpointService.defaultUrl,
    );

    final vpsUri = Uri.parse('wss://codefusion.example.com');
    await service.saveUri(vpsUri);
    expect(
      (await service.loadUri()).toString(),
      'wss://codefusion.example.com',
    );
  });

  test('access token is kept in the secure store, never in prefs', () async {
    final service = HostEndpointService(secureStorage: secure);
    expect(await service.loadAccessToken(), isNull);

    await service.saveAccessToken('  tok-123  ');
    expect(await service.loadAccessToken(), 'tok-123');
    expect(secure.values.values, contains('tok-123'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);

    await service.saveAccessToken('   ');
    expect(await service.loadAccessToken(), isNull);
    expect(secure.values, isEmpty);
  });

  test('a token left in prefs by an older build is migrated', () async {
    SharedPreferences.setMockInitialValues({
      'host_access_token_v1': 'legacy-token',
    });
    final service = HostEndpointService(secureStorage: secure);

    expect(await service.loadAccessToken(), 'legacy-token');
    expect(secure.values.values, contains('legacy-token'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('host_access_token_v1'), isFalse);
  });
}
