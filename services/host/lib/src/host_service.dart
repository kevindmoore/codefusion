import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/external_tool_service.dart';
import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/host_attachment_handler.dart';
import 'package:codefusion_host/src/host_connection_gate.dart';
import 'package:codefusion_host/src/host_conversation_handler.dart';
import 'package:codefusion_host/src/host_event_forwarder.dart';
import 'package:codefusion_host/src/host_event_log.dart';
import 'package:codefusion_host/src/host_git_handler.dart';
import 'package:codefusion_host/src/host_intelligence_handler.dart';
import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/host_log_handler.dart';
import 'package:codefusion_host/src/host_pairing_handler.dart';
import 'package:codefusion_host/src/host_path_policy.dart';
import 'package:codefusion_host/src/provider_command_service.dart';
import 'package:codefusion_host/src/host_project_handler.dart';
import 'package:codefusion_host/src/host_provider_handler.dart';
import 'package:codefusion_host/src/model_discovery_service.dart';
import 'package:codefusion_host/src/module_registry.dart';
import 'package:codefusion_host/src/runners/host_runner_handler.dart';
import 'package:codefusion_host/src/setup/host_setup_handler.dart';
import 'package:codefusion_host/src/setup/setup_checker.dart';
import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:codefusion_host/src/process_engine.dart';
import 'package:codefusion_host/src/remote/host_identity.dart';
import 'package:codefusion_host/src/remote/host_remote_handler.dart';
import 'package:codefusion_host/src/routing/host_routing_handler.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/stale_turn_recovery.dart';
import 'package:codefusion_host/src/terminals/host_terminal_handler.dart';
import 'package:codefusion_host/src/terminals/terminal_manager.dart';
import 'package:codefusion_host/src/host_turn_routes.dart';
import 'package:codefusion_host/src/turn_files_store.dart';
import 'package:connectivity/connectivity.dart';
import 'package:core/core.dart';
import 'package:intelligence/intelligence.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class CodeFusionHostService {
  CodeFusionHostService({
    required this.db,
    ProcessEngine? processEngine,
    GitEngine? gitEngine,
    ProviderRegistry? providerRegistry,
    ExternalToolService? externalToolService,
    ModuleRegistry? moduleRegistry,
    LifeOsAdapter? lifeOsAdapter,
    ModelDiscoveryService? modelDiscovery,
    this.hostLogPath,
    String? accessToken,
    HostRoutingHandler? routing,
    PermissionStore? permissionStore,
    this.setupStateFile,
    File? turnFilesFile,
    this._setupChecker,
    TerminalManager? terminalManager,
    this.identityFile,
    this.remoteConfigFile,
    this.lanAddress,
    this.tunnelExecutable,
    Directory? attachmentsDir,
    this.beaconBoard,
  }) : attachments = HostAttachmentHandler(
         dir: attachmentsDir,
         conversationExists: (id) async => await db.getConversation(id) != null,
       ),
       terminalManager = terminalManager ?? TerminalManager(),
       _turnFiles = TurnFilesStore(turnFilesFile),
       gate = HostConnectionGate(accessToken: accessToken),
       permissions = HostPermissionHandler(
         store: permissionStore ?? PermissionStore(null),
       ),
       routing =
           routing ?? HostRoutingHandler(configStore: RouterConfigStore(null)),
       processEngine = processEngine ?? ProcessEngine(),
       gitEngine = gitEngine ?? GitEngine(),
       providerRegistry = providerRegistry ?? createDefaultProviderRegistry(),
       externalToolService = externalToolService ?? ExternalToolService(),
       moduleRegistry = moduleRegistry ?? ModuleRegistry(),
       lifeOsAdapter = lifeOsAdapter ?? LifeOsAdapter(),
       modelDiscovery = modelDiscovery ?? ModelDiscoveryService() {
    intelligence = HostIntelligenceHandler(
      db: db,
      lifeOsAdapter: this.lifeOsAdapter,
    );
  }

  final CodeFusionDatabase db;
  final ProcessEngine processEngine;
  final GitEngine gitEngine;
  final ProviderRegistry providerRegistry;
  final ExternalToolService externalToolService;
  final ModuleRegistry moduleRegistry;
  final LifeOsAdapter lifeOsAdapter;
  final ModelDiscoveryService modelDiscovery;

  /// Kept across requests, so its cache lasts.
  late final ProviderCommandService providerCommands = ProviderCommandService(
    providerRegistry: providerRegistry,
  );
  final String? hostLogPath;
  late final HostLog log = HostLog(hostLogPath);
  final HostPermissionHandler permissions;
  final HostConnectionGate gate;
  late final HostIntelligenceHandler intelligence;
  final HostRoutingHandler routing;

  /// Files a phone attaches to a message, saved where the agent can read them.
  final HostAttachmentHandler attachments;

  /// Where the tunnel's sealed address is posted for paired phones; the
  /// public ntfy board when null. Tests pass a fake.
  final BeaconBoard? beaconBoard;

  /// Each conversation's last turn files, so they survive restarts.
  final TurnFilesStore _turnFiles;

  /// Turn state shared across requests, and sending and stopping turns.
  late final turns = HostTurnRoutes(
    db: db,
    providerRegistry: providerRegistry,
    permissions: permissions,
    emitEvent: _emitEvent,
    gitEngine: gitEngine,
    intelligence: intelligence,
    routing: routing,
    turnFiles: _turnFiles,
    log: log,
  );

  /// Where the first-run setup finish time is kept; `null` keeps it in memory.
  final File? setupStateFile;
  final SetupChecker? _setupChecker;
  late final setup = HostSetupHandler(
    checker:
        _setupChecker ??
        SetupChecker(
          routerBaseUrl: () async => (await routing.configStore.load()).baseUrl,
        ),
    stateFile: setupStateFile,
    // Installer output is live only: a reconnecting app re-checks instead.
    emitEvent: (method, payload) =>
        _emitEvent(method, payload, resumable: false),
    log: log,
  );
  late final runners = HostRunnerHandler(
    db: db,
    processEngine: processEngine,
    moduleRegistry: moduleRegistry,
    pathPolicy: pathPolicy,
  );
  final TerminalManager terminalManager;
  late final terminals = HostTerminalHandler(
    db: db,
    terminals: terminalManager,
  );
  late final HostPathPolicy pathPolicy = HostPathPolicy.forHost(
    db: db,
    gitEngine: gitEngine,
  );

  /// The Host's phone-connection key (`null`: in memory, for tests).
  final File? identityFile;

  /// Which phone access paths are on (`null`: in memory, for tests).
  final File? remoteConfigFile;

  /// Test overrides: the Wi-Fi bind address and the `cloudflared` path.
  final InternetAddress? lanAddress;
  final String? tunnelExecutable;
  HostRemoteHandler? _remote;
  HostRemoteHandler get remote => _remote!;

  HttpServer? _server;
  final Set<WebSocketChannel> _clients = {};

  /// Recent events kept for `events.resume`.
  final _events = HostEventLog();

  /// Differs on every start, so a reconnecting app can tell whether its
  /// event numbers still mean anything here (a restart numbers from 1).
  final instanceId = '$pid-${DateTime.now().microsecondsSinceEpoch}';
  int _idCounter = 0;

  late final _forwarder = HostEventForwarder(
    processEngine: processEngine,
    terminalManager: terminalManager,
    emitEvent: _emitEvent,
  );

  int get port => _server!.port;

  Future<void> start({int port = 0}) async {
    // Bind the port before touching shared state (DB recovery, attachment
    // pruning, event forwarding): if another Host already owns the port,
    // this throws SocketException without marking the running Host's active
    // conversations as interrupted.
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    try {
      await StaleTurnRecovery(db, log).run();
      // Old and oversized attachments go in the background.
      unawaited(
        attachments.prune().catchError(
          (Object e) => log.error('attachments', 'prune', error: e),
        ),
      );
      _forwarder.start();

      final wsHandler = webSocketHandler(
        (WebSocketChannel channel, String? _) => attachClient(channel),
      );

      final cascade = Cascade()
          .add((Request req) {
            if (req.url.path == 'health') {
              return Response.ok(
                jsonEncode({
                  'status': 'ok',
                  'protocol': HostMethods.protocolVersion,
                }),
                headers: {'content-type': 'application/json'},
              );
            }
            return Response.notFound('Not found');
          })
          .add(wsHandler);

      shelf_io.serveRequests(server, cascade.handler);
      _server = server;
    } catch (_) {
      await server.close(force: true);
      rethrow;
    }

    _remote = HostRemoteHandler(
      identity: await HostIdentity.loadOrCreate(identityFile),
      configFile: remoteConfigFile,
      attach: attachClient,
      log: log,
      lanAddress: lanAddress,
      tunnelExecutable: tunnelExecutable,
      accessToken: gate.accessToken,
      beaconBoard: beaconBoard,
    );
    await _remote!.start();
  }

  /// Serves one client connection: a local socket, or a phone's session
  /// after its end-to-end encrypted handshake. Every client must pass the
  /// access-token [gate] before anything else.
  void attachClient(WebSocketChannel channel) {
    _clients.add(channel);
    gate.opened(channel);
    void drop([Object? _]) {
      _clients.remove(channel);
      gate.closed(channel);
    }

    channel.stream.listen(
      (raw) => _handleMessage(channel, raw),
      onDone: drop,
      onError: drop,
    );
  }

  String _nextId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${++_idCounter}';

  void _emitEvent(
    String method,
    Map<String, Object?> payload, {
    bool resumable = true,
  }) {
    final env = _events.next(method, payload, resumable: resumable);
    final encoded = jsonEncode(env.toJson());
    for (final client in _clients.where(gate.isAdmitted).toList()) {
      client.sink.add(encoded);
    }
  }

  Future<void> _handleMessage(WebSocketChannel channel, dynamic raw) async {
    final HostEnvelope req;
    try {
      req = HostEnvelope.fromJson(
        (jsonDecode(raw as String) as Map).cast<String, Object?>(),
      );
    } catch (_) {
      gate.rejectMalformed(channel);
      return;
    }
    if (req.type != HostEnvelopeType.request) return;
    final allowed = gate.screen(channel, req);
    // A phone's messages are capped at a few KB until it proves the token.
    if (channel is SecureWebSocketChannel && gate.isAdmitted(channel)) {
      channel.maxMessageBytes = SecureRecordCodec.defaultMaxMessageBytes;
    }
    if (!allowed) return;

    void reply(HostEnvelopeType type, Map<String, Object?> payload) =>
        channel.sink.add(
          jsonEncode(
            HostEnvelope(
              type: type,
              method: req.method,
              requestId: req.requestId,
              payload: payload,
            ).toJson(),
          ),
        );

    if (req.method == HostMethods.eventsResume) {
      final afterSeq = (req.payload['afterSeq'] as int?) ?? 0;
      final missed = _events.since(afterSeq);
      reply(HostEnvelopeType.response, {'replayed': missed.length});
      for (final ev in missed) {
        channel.sink.add(jsonEncode(ev.toJson()));
      }
      return;
    }

    try {
      final payload = await _dispatch(req.method, req.payload);
      reply(HostEnvelopeType.response, payload);
    } catch (e, st) {
      log.error('request', req.method, error: e, stack: st);
      reply(HostEnvelopeType.error, {'message': e.toString()});
    }
  }

  Future<Map<String, Object?>> _dispatch(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.hostPing:
        return {
          'ok': true,
          'protocol': HostMethods.protocolVersion,
          'instance': instanceId,
        };

      case HostMethods.hostLogTail:
        return HostLogHandler(logPath: hostLogPath).tail(payload);

      case HostMethods.projectList:
      case HostMethods.projectAdd:
      case HostMethods.projectRemove:
      case HostMethods.projectUpdate:
        return HostProjectHandler(
          db: db,
          emitEvent: _emitEvent,
          nextId: _nextId,
        ).handle(method, payload);

      case HostMethods.projectWorktrees:
      case HostMethods.gitCaptureBaseline:
      case HostMethods.gitGetChanges:
      case HostMethods.gitGetFileDiff:
      case HostMethods.gitFileImages:
      case HostMethods.gitLog:
      case HostMethods.gitCreateWorktree:
      case HostMethods.gitRemoveWorktree:
      case HostMethods.gitBranches:
      case HostMethods.gitCreateBranch:
      case HostMethods.gitSwitchBranch:
      case HostMethods.gitStage:
      case HostMethods.gitUnstage:
      case HostMethods.gitStageHunk:
      case HostMethods.gitStagedFiles:
      case HostMethods.gitCommit:
      case HostMethods.gitPush:
      case HostMethods.fsList:
      case HostMethods.fsRead:
      case HostMethods.fsReadText:
      case HostMethods.fsWriteText:
        return HostGitHandler(
          gitEngine: gitEngine,
          pathPolicy: pathPolicy,
        ).handle(method, payload);

      case HostMethods.attachmentUpload:
        return attachments.upload(payload);

      case _ when HostConversationHandler.methods.contains(method):
        return HostConversationHandler(
          db: db,
          emitEvent: _emitEvent,
          nextId: _nextId,
          turnFiles: _turnFiles,
          cancelTurn: turns.cancelTurn,
          deleteAttachments: (id) => attachments
              .deleteConversation(id)
              .catchError(
                (Object e) => log.error('attachments', 'delete', error: e),
              ),
        ).handle(method, payload);

      case _ when HostProviderHandler.methods.contains(method):
        return HostProviderHandler(
          providerRegistry: providerRegistry,
          modelDiscovery: modelDiscovery,
          commands: providerCommands,
          pathPolicy: pathPolicy,
        ).handle(method, payload);

      case HostMethods.agentCancel:
        // Cancel means stop everything: messages still waiting for their turn
        // must not start the moment the running one is killed.
        return turns.cancel(payload);

      case HostMethods.conversationSend:
        return turns.send(payload);

      case HostMethods.permissionRespond:
      case HostMethods.permissionPending:
      case HostMethods.permissionRulesList:
      case HostMethods.permissionRulesDelete:
        return permissions.handle(method, payload);

      case HostMethods.layoutGet:
        return {'layoutJson': await db.getLayoutJson(payload['id'] as String)};

      case HostMethods.layoutSave:
        await db.saveLayoutJson(
          id: payload['id'] as String,
          name: (payload['name'] as String?) ?? 'default',
          layoutJson: payload['layoutJson'] as String,
          projectId: payload['projectId'] as String?,
        );
        return {'saved': true};

      case _ when HostRunnerHandler.methods.contains(method):
        return runners.handle(method, payload);

      case _ when HostTerminalHandler.methods.contains(method):
        return terminals.handle(method, payload);

      case _ when HostSetupHandler.methods.contains(method):
        return setup.handle(method, payload);

      case HostMethods.memoryList:
      case HostMethods.memorySave:
      case HostMethods.memoryDelete:
      case HostMethods.memoryRetrieve:
      case HostMethods.intelligenceStatus:
      case HostMethods.intelligenceConfigure:
        return intelligence.handle(method, payload);

      case HostMethods.routerGetConfig:
      case HostMethods.routerSaveConfig:
      case HostMethods.routerListModels:
      case HostMethods.routerLocalModels:
      case HostMethods.routerTest:
        return routing.handle(method, payload);
      case HostMethods.routerStatus:
        return routing.status(turns.availability.isAvailable);

      case _ when HostRemoteHandler.methods.contains(method):
        return remote.handle(method, payload);

      case _ when HostPairingHandler.methods.contains(method):
        return HostPairingHandler(
          db: db,
          identity: remote.identity,
          port: port,
          nextId: _nextId,
        ).handle(method, payload);

      case HostMethods.externalToolOpen:
        final opened = await externalToolService.open(
          toolId: (payload['toolId'] as String?) ?? 'idea',
          targetPath: await pathPolicy.requireAllowed(
            payload['targetPath'] as String,
            relativeTo: payload['projectRoot'] as String?,
          ),
          line: payload['line'] as int?,
          column: payload['column'] as int?,
        );
        return {'opened': opened};

      default:
        throw UnsupportedError('Unknown method: $method');
    }
  }

  Future<void> stop() async {
    setup.installer.dispose();
    await _forwarder.cancel();
    await terminalManager.dispose();
    await processEngine.dispose();
    await _remote?.stop();
    for (final c in _clients.toList()) {
      await c.sink.close();
    }
    await _server?.close(force: true);
  }
}
