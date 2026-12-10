import 'dart:async';

import 'package:codefusion/services/demo/demo_data.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// A pretend Host held in memory, for demo mode: it serves [DemoData] and
/// answers a sent message with a short, scripted agent turn. It never opens
/// a network connection, so the app can be tried (and store-reviewed)
/// without a Mac.
class DemoHostClient extends HostClient {
  DemoHostClient({this.step = const Duration(milliseconds: 350)})
    : super(Uri.parse('ws://127.0.0.1:1/demo'), heartbeatInterval: null);

  /// Pause between the steps of a scripted turn.
  final Duration step;

  final _events = StreamController<HostEnvelope>.broadcast();
  final _projects = DemoData.projects();
  final _conversations = DemoData.conversations();
  final _history = DemoData.history();
  var _seq = 0;
  var _ids = 0;

  @override
  bool get isConnected => true;

  @override
  Stream<HostEnvelope> get events => _events.stream;

  @override
  Stream<void> get connectionLost => const Stream.empty();

  @override
  Future<void> connect({bool resumeEvents = false}) async {}

  @override
  Future<bool> checkAlive({Duration timeout = const Duration(seconds: 10)}) =>
      Future.value(true);

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> dispose() async {
    await _events.close();
  }

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async => switch (method) {
    HostMethods.projectList => {
      'projects': [for (final p in _projects) p.toJson()],
    },
    HostMethods.projectUpdate => {'project': payload['project']},
    HostMethods.conversationList => {
      'conversations': [
        for (final c in _conversations[payload['projectId']] ?? const [])
          c.toJson(),
      ],
    },
    HostMethods.conversationMessages => {
      'messages': [
        for (final m in _history[payload['conversationId']] ?? const [])
          m.toJson(),
      ],
      if (payload['conversationId'] == DemoData.conversationId)
        'turnChangedFiles': DemoData.changedFiles.take(2).toList(),
    },
    HostMethods.conversationCreate => {'conversation': _create(payload)},
    HostMethods.conversationUpdate => {'conversation': payload['conversation']},
    HostMethods.conversationSend => _send(payload),
    HostMethods.setupStatus => {
      'items': const [],
      'completedAt': DemoData.at(600).toIso8601String(),
    },
    HostMethods.gitCaptureBaseline => {
      'baseline': {
        'assignmentId': payload['assignmentId'],
        'repositoryDir': payload['repositoryDir'],
        'executionDir': payload['executionDir'],
        'branch': 'main',
        'baseSha': 'a1b2c3d4e5f6',
        'capturedAt': DemoData.at(40).toIso8601String(),
      },
    },
    HostMethods.gitGetChanges =>
      payload['executionDir'] == DemoData.rootPath
          ? {'files': DemoData.changedFiles}
          : {'files': const []},
    HostMethods.gitGetFileDiff => {
      'hunks': [DemoData.hunk()],
    },
    // Anything else (runners, terminals, usage, settings): nothing to show.
    _ => const {},
  };

  Map<String, Object?> _create(Map<String, Object?> payload) {
    final now = DateTime.now().toUtc();
    final conversation = Conversation(
      id: 'demo-new-${++_ids}',
      projectId: payload['projectId'] as String,
      title: payload['title'] as String? ?? 'New conversation',
      provider: ProviderKind.values.firstWhere(
        (p) => p.name == payload['provider'],
        orElse: () => ProviderKind.claudeCode,
      ),
      model: payload['model'] as String?,
      effort: payload['effort'] as String?,
      createdAt: now,
      updatedAt: now,
    );
    (_conversations[conversation.projectId] ??= []).insert(0, conversation);
    return conversation.toJson();
  }

  Map<String, Object?> _send(Map<String, Object?> payload) {
    final cid = payload['conversationId'] as String;
    final text = payload['text'] as String? ?? '';
    _remember(cid, 'user', text);
    unawaited(_playTurn(cid));
    return const {};
  }

  void _remember(String cid, String role, String text, {String? tool}) {
    (_history[cid] ??= []).add(
      ConversationMessage(
        id: 'demo-m-${++_ids}',
        conversationId: cid,
        role: role,
        text: text,
        toolDetails: tool,
        createdAt: DateTime.now().toUtc(),
      ),
    );
  }

  void _delta(Map<String, Object?> payload) {
    if (_events.isClosed) return;
    _events.add(
      HostEnvelope(
        type: HostEnvelopeType.event,
        method: HostMethods.eventAgentDelta,
        seq: ++_seq,
        payload: payload,
      ),
    );
  }

  /// A short agent turn: reads a file, runs a check, then answers.
  Future<void> _playTurn(String cid) async {
    Future<void> pause() => Future<void>.delayed(step);
    _delta({'conversationId': cid, 'status': 'working'});
    final read = DemoData.toolInput(
      'file_path',
      '${DemoData.rootPath}/lib/data/forecast_repository.dart',
    );
    final run = DemoData.toolInput('command', 'flutter analyze');
    for (final (name, input) in [('Read', read), ('Bash', run)]) {
      await pause();
      _remember(cid, 'tool', 'Used tool: $name', tool: input);
      _delta({'conversationId': cid, 'toolName': name, 'toolInput': input});
    }
    await pause();
    final words = DemoData.reply.split(' ');
    for (var i = 0; i < words.length; i += 6) {
      final end = i + 6 < words.length ? i + 6 : words.length;
      final chunk = words.sublist(i, end).join(' ');
      _delta({'conversationId': cid, 'text': i == 0 ? chunk : ' $chunk'});
      await Future<void>.delayed(step ~/ 4);
    }
    _remember(cid, 'assistant', DemoData.reply);
    _delta({
      'conversationId': cid,
      'done': true,
      'status': 'completed',
      'turnChangedFiles': const [],
    });
  }
}
