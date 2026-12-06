import 'dart:async';

import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// What [FakeHostClient.sendMessage] was asked to send.
typedef SentMessage = ({
  String conversationId,
  String text,
  ProviderKind? provider,
  String? workingDirectory,
  String? nativeSessionId,
  String? model,
});

/// A Host in memory: records sends, serves set lists, and can drop or
/// refuse connections.
class FakeHostClient extends HostClient {
  FakeHostClient({this.connected = true})
    : super(Uri.parse('ws://127.0.0.1:1/ws'), heartbeatInterval: null);

  bool connected;
  int failConnects = 0;
  final eventsController = StreamController<HostEnvelope>.broadcast();
  final lostController = StreamController<void>.broadcast();
  final sent = <SentMessage>[];
  final renamed = <Conversation>[];

  /// Thrown by the next [sendMessage] calls while set.
  Object? sendError;
  List<Project> projectList = const [];
  Map<String, List<Conversation>> conversations = const {};
  Map<String, List<ConversationMessage>> history = const {};

  /// Drops the connection the way a dead socket would.
  void drop() {
    connected = false;
    lostController.add(null);
  }

  void emit(String method, Map<String, Object?> payload) =>
      eventsController.add(
        HostEnvelope(
          type: HostEnvelopeType.event,
          method: method,
          seq: 1,
          payload: payload,
        ),
      );

  @override
  bool get isConnected => connected;

  @override
  Stream<HostEnvelope> get events => eventsController.stream;

  @override
  Stream<void> get connectionLost => lostController.stream;

  @override
  Future<void> connect({bool resumeEvents = false}) async {
    if (failConnects > 0) {
      failConnects--;
      throw StateError('Host not up yet');
    }
    connected = true;
  }

  @override
  Future<List<Project>> listProjects() async => projectList;

  @override
  Future<List<Conversation>> listConversations(String projectId) async =>
      conversations[projectId] ?? const [];

  @override
  Future<
    ({List<ConversationMessage> messages, List<GitChangedFile>? turnFiles})
  >
  conversationHistory(String conversationId) async =>
      (messages: history[conversationId] ?? const [], turnFiles: null);

  @override
  Future<Conversation> updateConversation(Conversation conversation) async {
    renamed.add(conversation);
    return conversation;
  }

  @override
  Future<void> sendMessage(
    String conversationId,
    String text, {
    bool executeProvider = false,
    ProviderKind? provider,
    String? workingDirectory,
    String? nativeSessionId,
    String? model,
    String? effort,
  }) async {
    final error = sendError;
    if (error != null) throw error;
    sent.add((
      conversationId: conversationId,
      text: text,
      provider: provider,
      workingDirectory: workingDirectory,
      nativeSessionId: nativeSessionId,
      model: model,
    ));
  }

  @override
  Future<List<RunnerConfig>> listRunners(String projectId) async => const [];

  @override
  Future<GitBaseline> captureBaseline({
    required String assignmentId,
    required String repositoryDir,
    required String executionDir,
    String? worktreePath,
  }) => Future.error(StateError('no git here'));

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async => const {};
}
