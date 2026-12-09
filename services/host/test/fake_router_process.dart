import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A process that prints [stdout]/[stderr] and exits with [exitCode], or
/// never exits when [hang] is set (until killed). With [holdOutput] it
/// exits but its pipes stay open until killed, like a process whose
/// background child still holds stdout.
class FakeRouterProcess implements Process {
  FakeRouterProcess({
    String stdout = '',
    String stderr = '',
    int exitCode = 0,
    bool hang = false,
    this.holdOutput = false,
  }) {
    _stdin.stream.listen((_) {});
    _out.add(utf8.encode(stdout));
    _err.add(utf8.encode(stderr));
    if (!hang) _finish(exitCode);
  }

  final bool holdOutput;
  final _out = StreamController<List<int>>();
  final _err = StreamController<List<int>>();
  final _exit = Completer<int>();
  final _stdin = StreamController<List<int>>();
  final killed = <ProcessSignal>[];

  void _closePipes() {
    unawaited(_out.close());
    unawaited(_err.close());
  }

  void _finish(int code) {
    if (_exit.isCompleted) return;
    if (!holdOutput) _closePipes();
    _exit.complete(code);
  }

  @override
  Stream<List<int>> get stdout => _out.stream;

  @override
  Stream<List<int>> get stderr => _err.stream;

  @override
  late final IOSink stdin = IOSink(_stdin.sink);

  @override
  Future<int> get exitCode => _exit.future;

  @override
  int get pid => 4242;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    killed.add(signal);
    _finish(-9);
    _closePipes();
    return true;
  }
}

/// The CLI's `--output-format json` result carrying [answer].
String cliResult(Map<String, Object?> answer) => jsonEncode({
  'type': 'result',
  'subtype': 'success',
  'is_error': false,
  'result': '',
  'structured_output': answer,
});
