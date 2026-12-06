import 'dart:convert';

import 'package:codefusion_host/src/runners/flutter_machine_session.dart';
import 'package:test/test.dart';

String _event(String name, Map<String, Object?> params) => jsonEncode([
  {'event': name, 'params': params},
]);

void main() {
  late List<String> sent;
  late FlutterMachineSession session;

  setUp(() {
    sent = [];
    session = FlutterMachineSession(sent.add);
  });

  /// Answers the last request the session sent with [reply].
  void answer(Map<String, Object?> reply) {
    final request = (jsonDecode(sent.last) as List).single as Map;
    session.handleLine(
      jsonEncode([
        {'id': request['id'], ...reply},
      ]),
    );
  }

  test('turns machine events into readable log lines', () {
    final lines = [
      ...session.handleLine('Resolving dependencies...'),
      ...session.handleLine(_event('daemon.connected', {'pid': 1})),
      ...session.handleLine(
        _event('app.start', {
          'appId': 'a1',
          'deviceId': 'macos',
          'mode': 'debug',
        }),
      ),
      ...session.handleLine(
        _event('daemon.logMessage', {'level': 'trace', 'message': 'noise'}),
      ),
      ...session.handleLine(
        _event('app.debugPort', {
          'appId': 'a1',
          'wsUri': 'ws://127.0.0.1:1/ws',
        }),
      ),
      ...session.handleLine(_event('app.started', {'appId': 'a1'})),
      ...session.handleLine(
        _event('app.log', {'appId': 'a1', 'log': 'one\ntwo'}),
      ),
      ...session.handleLine(
        _event('app.log', {'appId': 'a1', 'log': 'bad', 'error': true}),
      ),
    ];
    expect(lines.map((l) => l.text), [
      'Resolving dependencies...',
      'Launching on macos (debug)…',
      'VM service: ws://127.0.0.1:1/ws',
      'App started. Hot reload is ready.',
      'one',
      'two',
      'bad',
    ]);
    expect(lines.last.isError, isTrue);
    expect(session.appId, 'a1');
    expect(session.vmServiceUri, 'ws://127.0.0.1:1/ws');
  });

  test('keeps the web URL Flutter reports', () {
    session.handleLine(
      _event('app.webLaunchUrl', {'url': 'http://localhost:5000'}),
    );
    expect(session.webUrl, 'http://localhost:5000');
  });

  test('hot reload sends app.restart and reports success', () async {
    session.handleLine(_event('app.start', {'appId': 'a1'}));
    final result = session.restart(full: false);
    final request = (jsonDecode(sent.single) as List).single as Map;
    expect(request['method'], 'app.restart');
    expect(request['params'], containsPair('fullRestart', false));
    expect(request['params'], containsPair('appId', 'a1'));
    answer({
      'result': {'code': 0, 'message': ''},
    });
    final r = await result;
    expect(r.ok, isTrue);
    expect(r.message, startsWith('Hot reload done in'));
  });

  test('a failed reload carries Flutter\'s message', () async {
    session.handleLine(_event('app.start', {'appId': 'a1'}));
    final result = session.restart(full: true);
    answer({
      'result': {'code': 1, 'message': 'Compilation error in main.dart'},
    });
    final r = await result;
    expect(r.ok, isFalse);
    expect(r.message, 'Hot restart failed: Compilation error in main.dart');
  });

  test('reload before the app starts fails without sending', () async {
    final r = await session.restart(full: false);
    expect(r.ok, isFalse);
    expect(sent, isEmpty);
  });

  test('no answer times out; the tool exiting fails the request', () async {
    session.handleLine(_event('app.start', {'appId': 'a1'}));
    final slow = await session.restart(
      full: false,
      timeout: const Duration(milliseconds: 20),
    );
    expect(slow.message, 'Hot reload got no answer from Flutter.');

    session.handleLine(_event('app.start', {'appId': 'a1'}));
    final pending = session.restart(full: false);
    session.close();
    final r = await pending;
    expect(r.ok, isFalse);
    expect(r.message, contains('the Flutter tool exited'));
  });

  test('app.stop clears the app id', () {
    session.handleLine(_event('app.start', {'appId': 'a1'}));
    final lines = session.handleLine(_event('app.stop', {'appId': 'a1'}));
    expect(lines.single.text, 'App stopped.');
    expect(session.isStarted, isFalse);
  });
}
