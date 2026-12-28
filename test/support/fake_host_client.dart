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
  final createdConversations = <Conversation>[];
  final renamed = <Conversation>[];

  /// When true, [createConversation] mimics an older Host that ignores
  /// `model` and `effort` on creation.
  bool ignoreCreateModel = false;

  /// Thrown by the next [sendMessage] calls while set.
  Object? sendError;

  /// Thrown by the next [sendMessage] call after the message was taken, as
  /// when the connection drops before the Host's answer arrives.
  Object? lostAnswerError;
  final seenClientIds = <String>{};
  final clientIds = <String?>[];

  /// Whether each send asked to stop the running turn ("Send now").
  final interrupts = <bool>[];
  List<Project> projectList = const [];
  Map<String, List<Conversation>> conversations = const {};
  Map<String, List<ConversationMessage>> history = const {};

  /// The changed files the Host has kept, per conversation.
  Map<String, List<GitChangedFile>> turnFiles = const {};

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

  /// The project [addProject] answers with, as the Host does: its "project
  /// updated" event is delivered before the reply when [eventFirst] is set.
  Project? addedProject;
  bool eventFirst = true;

  @override
  Future<Project> addProject(String rootPath, {String? name}) async {
    final project = addedProject!;
    if (eventFirst) {
      emit(HostMethods.eventProjectUpdated, {'project': project.toJson()});
      await Future<void>.delayed(Duration.zero);
    }
    return project;
  }

  /// Projects the app saved, in order.
  final updatedProjects = <Project>[];

  @override
  Future<Project> updateProject(Project project) async {
    updatedProjects.add(project);
    projectList = [
      for (final p in projectList)
        if (p.id == project.id) project else p,
    ];
    return project;
  }

  /// Which projects' chats the app asked for, in order.
  final conversationRequests = <String>[];

  @override
  Future<List<Conversation>> listConversations(String projectId) async {
    conversationRequests.add(projectId);
    return conversations[projectId] ?? const [];
  }

  @override
  Future<
    ({List<ConversationMessage> messages, List<GitChangedFile>? turnFiles})
  >
  conversationHistory(String conversationId) async => (
    messages: history[conversationId] ?? const [],
    turnFiles: turnFiles[conversationId],
  );

  @override
  Future<Conversation> createConversation({
    required String projectId,
    required String title,
    ProviderKind provider = ProviderKind.claudeCode,
    String? model,
    String? effort,
  }) async {
    final now = DateTime.now().toUtc();
    final conv = Conversation(
      id: 'conv-${createdConversations.length + 1}',
      projectId: projectId,
      title: title,
      provider: provider,
      model: ignoreCreateModel ? null : model,
      effort: ignoreCreateModel ? null : effort,
      createdAt: now,
      updatedAt: now,
    );
    createdConversations.add(conv);
    return conv;
  }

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
    String? clientMessageId,
    bool interrupt = false,
  }) async {
    final error = sendError;
    if (error != null) throw error;
    clientIds.add(clientMessageId);
    interrupts.add(interrupt);
    // Like the Host: a message it already took is not taken again.
    if (clientMessageId == null || seenClientIds.add(clientMessageId)) {
      sent.add((
        conversationId: conversationId,
        text: text,
        provider: provider,
        workingDirectory: workingDirectory,
        nativeSessionId: nativeSessionId,
        model: model,
      ));
    }
    final lost = lostAnswerError;
    lostAnswerError = null;
    if (lost != null) throw lost;
  }

  /// What the app answered to permission prompts and questions.
  final permissionResponses =
      <({String requestId, bool approved, Map<String, String> answers})>[];

  @override
  Future<void> respondToPermission(
    String requestId,
    bool approved, {
    PermissionRemember remember = PermissionRemember.none,
    List<String> rules = const [],
    Map<String, String> answers = const {},
  }) async {
    permissionResponses.add((
      requestId: requestId,
      approved: approved,
      answers: answers,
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
  ]) async => switch (method) {
    HostMethods.permissionPending => {'requests': openPermissions},
    HostMethods.permissionDangerList => {'projectIds': ?dangerIds?.toList()},
    HostMethods.permissionDangerSet => _setDanger(payload),
    HostMethods.gitFileImages => fileImages,
    _ => const {},
  };

  /// The answer to `git.fileImages`: base64 `before`/`after`, `tooLarge`.
  Map<String, Object?> fileImages = const {};

  /// The projects the Host has in danger mode; `null` is an older Host.
  Set<String>? dangerIds;

  Map<String, Object?> _setDanger(Map<String, Object?> payload) {
    final id = payload['projectId']! as String;
    payload['enabled'] == true ? dangerIds?.add(id) : dangerIds?.remove(id);
    return const {};
  }

  /// Prompts the Host has open, for `permission.pending`.
  List<Map<String, Object?>> openPermissions = [];
}
