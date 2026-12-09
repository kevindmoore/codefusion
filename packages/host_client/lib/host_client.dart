import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:host_client/src/host_channel_opener.dart';
import 'package:host_client/src/host_heartbeat.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

export 'src/host_channel_opener.dart';
export 'src/host_client_attachment_actions.dart';
export 'src/host_client_git_actions.dart';
export 'src/host_client_intelligence_actions.dart';
export 'src/host_client_pairing_actions.dart';
export 'src/host_client_permission_actions.dart';
export 'src/host_client_provider_actions.dart';
export 'src/host_client_remote_actions.dart';
export 'src/host_client_routing_actions.dart';
export 'src/host_client_runner_actions.dart';
export 'src/host_client_terminal_actions.dart';
export 'src/host_client_usage_actions.dart';
export 'src/host_client_workspace_actions.dart';
export 'src/host_client_worktree_actions.dart';
export 'src/remote_access_info.dart';
export 'src/tunnel_address_finder.dart';

export 'package:connectivity/connectivity.dart' show BeaconBoard, TunnelBeacon;

class HostClient {
  HostClient(
    this.uri, {
    this.accessToken,
    this.hostKey,
    this.alternateUris = const [],
    this.discoverUri,
    this.onDiscovered,
    this.heartbeatInterval = const Duration(seconds: 20),
    this.heartbeatTimeout = const Duration(seconds: 15),
    this.connectTimeout = const Duration(seconds: 15),
  });

  Uri uri;

  /// How often a quiet connection is pinged; `null` turns the check off.
  /// A socket can stay "open" after the network under it is gone (a phone
  /// that changed networks, a sleeping Mac); after two pings in a row with
  /// no answer within [heartbeatTimeout] (and nothing else from the Host)
  /// the connection counts as lost, so [connectionLost] fires and the app
  /// reconnects. See [HostHeartbeat]. The ping is an ordinary request, so
  /// it works the same over the end-to-end encrypted channel.
  final Duration? heartbeatInterval;
  final Duration heartbeatTimeout;

  /// Bounds each request [connect] makes once the socket is open
  /// (authenticating, the first ping, the event replay), so a Host that
  /// accepts the socket but never answers fails the attempt instead of
  /// leaving it hanging.
  final Duration connectTimeout;

  /// Asked for a fresh address when none of [uri] and [alternateUris]
  /// answers, for example a free tunnel that restarted under a new name.
  /// Only used for end-to-end encrypted connections ([hostKey] set), so the
  /// Noise handshake proves the address leads to the right Host.
  Future<Uri?> Function()? discoverUri;

  /// Told about an address [discoverUri] found that worked, so the app can
  /// save it for next time.
  void Function(Uri uri)? onDiscovered;

  /// Sent as the first request on every connection when set. Takes effect on
  /// the next [connect].
  String? accessToken;

  /// The Host's public key (base64url) from its QR code. When set, every
  /// connection is end-to-end encrypted to it (see [HostChannelOpener]).
  String? hostKey;

  /// Tried in order when [uri] cannot be reached, for example a relay when
  /// the phone is away from the Mac's Wi-Fi.
  List<Uri> alternateUris;

  /// The address the current connection uses.
  Uri? get connectedUri => isConnected ? _connectedUri : null;
  Uri? _connectedUri;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  int _reqCounter = 0;
  int _lastSeenSeq = 0;

  /// The Host process our event numbers came from (`host.ping` `instance`).
  String? _hostInstance;
  Future<void>? _connecting;
  HostHeartbeat? _heartbeat;

  final Map<String, Completer<Map<String, Object?>>> _pending = {};
  final _eventsController = StreamController<HostEnvelope>.broadcast();
  final _lostController = StreamController<void>.broadcast();

  Stream<HostEnvelope> get events => _eventsController.stream;

  /// Fires when the connection drops on its own (Host restarted, network
  /// gone, the phone's OS closed the socket). Not for [disconnect].
  Stream<void> get connectionLost => _lostController.stream;
  int get lastSeenSeq => _lastSeenSeq;
  bool get isConnected => _channel != null;

  /// Updates the target WebSocket endpoint and resets any active connection.
  Future<void> setUri(Uri nextUri) async {
    if (uri == nextUri && isConnected) return;
    await disconnect();
    uri = nextUri;
  }

  /// True when [target] keeps the session (access token, prompts, code)
  /// off the network in clear text: `wss://`, or `ws://` to this machine.
  static bool isSecureTransport(Uri target) {
    if (target.scheme == 'wss') return true;
    if (target.scheme != 'ws') return false;
    final host = target.host.toLowerCase();
    return host == 'localhost' ||
        host == '::1' ||
        host == '[::1]' ||
        RegExp(r'^127(\.\d{1,3}){3}$').hasMatch(host);
  }

  /// Opens a connection, closing any current one first. A call made while
  /// another is still connecting shares that attempt: two at once (the
  /// reconnector and the app coming to the foreground) used to open two
  /// sockets and leak the first.
  Future<void> connect({bool resumeEvents = false}) =>
      _connecting ??= _connect(resumeEvents: resumeEvents)
          .whenComplete(() => _connecting = null);

  Future<void> _connect({required bool resumeEvents}) async {
    await disconnect();
    // Count events afresh: a restarted Host numbers from 1 again, and the
    // old count would drop all of them (a chat made on the Mac never showed
    // on the phone). What we had seen is kept to ask for a replay below.
    final resumeAfter = resumeEvents ? _lastSeenSeq : 0;
    _lastSeenSeq = 0;
    final channel = await _openFirstReachable();
    _channel = channel;

    _heartbeat = HostHeartbeat(
      ping: () => request(HostMethods.hostPing),
      onDead: () => _dropDead(channel),
      interval: heartbeatInterval,
      timeout: heartbeatTimeout,
    );
    _sub = channel.stream.listen(
      (raw) {
        if (identical(_channel, channel)) _heartbeat?.sawTraffic();
        final jsonMap = (jsonDecode(raw as String) as Map)
            .cast<String, Object?>();
        final env = HostEnvelope.fromJson(jsonMap);
        if (env.type == HostEnvelopeType.event) {
          final seq = env.seq ?? 0;
          if (seq > _lastSeenSeq) {
            _lastSeenSeq = seq;
            _eventsController.add(env);
          }
          return;
        }
        final reqId = env.requestId;
        if (reqId != null) {
          final completer = _pending.remove(reqId);
          if (env.type == HostEnvelopeType.error) {
            completer?.completeError(
              StateError(env.payload['message'] as String? ?? 'Host error'),
            );
          } else {
            completer?.complete(env.payload);
          }
        }
      },
      onDone: () => _closed(channel),
      onError: (_) => _closed(channel),
    );

    // Prove the connection is usable before reporting success: authenticate
    // when we hold a token, otherwise ping so an auth-enforcing Host answers
    // "Authentication required" here rather than on some later call.
    final String? instance;
    try {
      final token = accessToken?.trim();
      if (token != null && token.isNotEmpty) {
        await request(HostMethods.hostAuthenticate, {
          'token': token,
        }).timeout(connectTimeout);
      }
      final ping = await request(HostMethods.hostPing).timeout(connectTimeout);
      instance = ping['instance'] as String?;
      // Same Host process as before: replay what was sent while we were
      // away (a running turn's reply, a permission prompt). Its reply is
      // saved only when the turn ends, so reloading the chat would miss it.
      if (resumeAfter > 0 && instance != null && instance == _hostInstance) {
        await request(HostMethods.eventsResume, {
          'afterSeq': resumeAfter,
        }).timeout(connectTimeout);
      }
    } catch (_) {
      await disconnect();
      rethrow;
    }
    _hostInstance = instance;
    if (identical(_channel, channel)) _heartbeat?.start();
  }

  /// Pings now, e.g. when the app returns from the background: the heartbeat
  /// timer doesn't run while a phone sleeps, so a socket that died meanwhile
  /// still looks connected. A dead one is dropped, which fires
  /// [connectionLost]. True when the Host answered (or sent anything else)
  /// within [timeout]; a phone just woken may need a few seconds for its
  /// network to come back, so the wait is not short.
  Future<bool> checkAlive({Duration timeout = const Duration(seconds: 10)}) {
    final beat = _heartbeat;
    if (_channel == null || beat == null) return Future.value(false);
    return beat.check(timeout);
  }

  void _dropDead(WebSocketChannel channel) {
    if (!identical(_channel, channel)) return;
    final sub = _sub;
    _sub = null;
    unawaited(sub?.cancel());
    unawaited(channel.sink.close().catchError((Object _) => null));
    _closed(channel);
  }

  /// Opens [uri], then each of [alternateUris] in turn. An address that has
  /// a fallback gets a short timeout, since an unreachable Wi-Fi address
  /// would otherwise hang until the operating system gives up. The last
  /// address keeps the opener's default (none for a plain connection).
  Future<WebSocketChannel> _openFirstReachable() async {
    final targets = [uri, ...alternateUris];
    final errors = <String>[];
    for (var i = 0; i < targets.length; i++) {
      final hasFallback = i < targets.length - 1;
      try {
        final channel = await HostChannelOpener.open(
          targets[i],
          isSecureTransport: isSecureTransport,
          hostKey: hostKey,
          // The last address: an encrypted connection is bounded by the
          // opener (15 s); a plain one fails when the system gives up.
          timeout: hasFallback ? const Duration(seconds: 4) : null,
        );
        _connectedUri = targets[i];
        return channel;
      } catch (e) {
        if (targets.length == 1 && !_canDiscover) rethrow;
        errors.add('${targets[i]}: $e');
      }
    }
    final found = _canDiscover ? await _discover() : null;
    if (found != null && !targets.contains(found)) {
      try {
        final channel = await HostChannelOpener.open(
          found,
          isSecureTransport: isSecureTransport,
          hostKey: hostKey,
        );
        _connectedUri = found;
        onDiscovered?.call(found);
        return channel;
      } catch (e) {
        errors.add('$found: $e');
      }
    }
    if (errors.length == 1) throw StateError(errors.single);
    throw StateError('Could not reach the Host. ${errors.join('; ')}');
  }

  bool get _canDiscover => discoverUri != null && hostKey != null;

  /// A lookup failure is not the connection's error; report the addresses.
  Future<Uri?> _discover() async {
    try {
      return await discoverUri!();
    } catch (_) {
      return null;
    }
  }

  /// Fails every in-flight request so callers never wait on a dead socket.
  void _closed(WebSocketChannel channel) {
    if (!identical(_channel, channel)) return;
    _channel = null;
    _heartbeat?.stop();
    _heartbeat = null;
    _failPending();
    if (!_lostController.isClosed) _lostController.add(null);
  }

  void _failPending() {
    final pending = _pending.values.toList();
    _pending.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('Connection to Host closed'));
      }
    }
  }

  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) {
    final channel = _channel;
    if (channel == null) {
      return Future.error(StateError('HostClient is not connected'));
    }
    final id = 'req-${++_reqCounter}';
    final completer = Completer<Map<String, Object?>>();
    _pending[id] = completer;

    final env = HostEnvelope(
      type: HostEnvelopeType.request,
      method: method,
      requestId: id,
      payload: payload,
    );
    channel.sink.add(jsonEncode(env.toJson()));
    return completer.future;
  }

  Future<List<Project>> listProjects() async {
    final res = await request(HostMethods.projectList);
    final items = (res['projects'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(Project.fromJson).toList();
  }

  Future<Project> addProject(String rootPath, {String? name}) async {
    final res = await request(HostMethods.projectAdd, {
      'rootPath': rootPath,
      'name': ?name,
    });
    return Project.fromJson((res['project'] as Map).cast<String, Object?>());
  }

  Future<Project> updateProject(Project project) async {
    final res = await request(HostMethods.projectUpdate, {
      'project': project.toJson(),
    });
    return Project.fromJson((res['project'] as Map).cast<String, Object?>());
  }

  Future<void> removeProject(String id) =>
      request(HostMethods.projectRemove, {'id': id});

  Future<List<Conversation>> listConversations(String projectId) async {
    final res = await request(HostMethods.conversationList, {
      'projectId': projectId,
    });
    final items = (res['conversations'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(Conversation.fromJson).toList();
  }

  Future<Conversation> createConversation({
    required String projectId,
    required String title,
    ProviderKind provider = ProviderKind.claudeCode,
    String? model,
    String? effort,
  }) async {
    final res = await request(HostMethods.conversationCreate, {
      'projectId': projectId,
      'title': title,
      'provider': provider.name,
      'model': ?model,
      'effort': ?effort,
    });
    return Conversation.fromJson(
      (res['conversation'] as Map).cast<String, Object?>(),
    );
  }

  Future<Conversation> updateConversation(Conversation conversation) async {
    final res = await request(HostMethods.conversationUpdate, {
      'conversation': conversation.toJson(),
    });
    return Conversation.fromJson(
      (res['conversation'] as Map).cast<String, Object?>(),
    );
  }

  Future<void> deleteConversation(String id) async {
    await request(HostMethods.conversationDelete, {'id': id});
  }

  Future<List<ConversationMessage>> listConversationMessages(
    String conversationId,
  ) async => (await conversationHistory(conversationId)).messages;

  /// A conversation's messages plus the files its last turn changed. The
  /// files are null when the Host doesn't know them (an older Host, or a
  /// turn it could not compare); empty when that turn changed none.
  Future<
    ({List<ConversationMessage> messages, List<GitChangedFile>? turnFiles})
  >
  conversationHistory(String conversationId) async {
    final res = await request(HostMethods.conversationMessages, {
      'conversationId': conversationId,
    });
    final items = (res['messages'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    final rawFiles = res['turnChangedFiles'];
    return (
      messages: items.map(ConversationMessage.fromJson).toList(),
      turnFiles: rawFiles is List
          ? [
              for (final f in rawFiles)
                if (f is Map)
                  GitChangedFile.fromJson(f.cast<String, Object?>()),
            ]
          : null,
    );
  }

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
    await request(HostMethods.conversationSend, {
      'conversationId': conversationId,
      'text': text,
      // "Send now": stop the running turn and run this message next,
      // instead of waiting for the turn to finish.
      if (interrupt) 'interrupt': true,
      // Lets the Host drop a resend of a message it already took.
      'clientMessageId': ?clientMessageId,
      'executeProvider': executeProvider,
      if (provider != null) 'provider': provider.name,
      'workingDirectory': ?workingDirectory,
      'nativeSessionId': ?nativeSessionId,
      'model': ?model,
      'effort': ?effort,
    });
  }

  Future<GitBaseline> captureBaseline({
    required String assignmentId,
    required String repositoryDir,
    required String executionDir,
    String? worktreePath,
  }) async {
    final res = await request(HostMethods.gitCaptureBaseline, {
      'assignmentId': assignmentId,
      'repositoryDir': repositoryDir,
      'executionDir': executionDir,
      'worktreePath': ?worktreePath,
    });
    return GitBaseline.fromJson(
      (res['baseline'] as Map).cast<String, Object?>(),
    );
  }

  Future<List<RunnerConfig>> listRunners(String projectId) async {
    final res = await request(HostMethods.runnerList, {'projectId': projectId});
    final items = (res['runners'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(RunnerConfig.fromJson).toList();
  }

  /// [remember] saves the answer as a rule (or [rules]) for later requests.
  /// [answers] (question text to the answer chosen) respond to an agent's
  /// questions instead of a permission prompt.
  Future<void> respondToPermission(
    String requestId,
    bool approved, {
    PermissionRemember remember = PermissionRemember.none,
    List<String> rules = const [],
    Map<String, String> answers = const {},
  }) => request(HostMethods.permissionRespond, {
    'requestId': requestId,
    'approved': approved,
    'remember': remember.name,
    if (rules.isNotEmpty) 'rules': rules,
    if (answers.isNotEmpty) 'answers': answers,
  });

  Future<void> disconnect() async {
    _heartbeat?.stop();
    _heartbeat = null;
    await _sub?.cancel();
    _sub = null;
    await _channel?.sink.close();
    _channel = null;
    _failPending();
  }

  Future<void> dispose() async {
    await disconnect();
    await _eventsController.close();
    await _lostController.close();
  }
}
