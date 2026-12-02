import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/external_tool_service.dart';
import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/host_agent_handler.dart';
import 'package:codefusion_host/src/host_git_handler.dart';
import 'package:codefusion_host/src/host_pairing_handler.dart';
import 'package:codefusion_host/src/log_redactor.dart';
import 'package:codefusion_host/src/model_discovery_service.dart';
import 'package:codefusion_host/src/module_registry.dart';
import 'package:codefusion_host/src/permission_broker.dart';
import 'package:codefusion_host/src/process_engine.dart';
import 'package:core/core.dart';
import 'package:intelligence/intelligence.dart';
import 'package:path/path.dart' as p;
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
  }) : processEngine = processEngine ?? ProcessEngine(),
       gitEngine = gitEngine ?? GitEngine(),
       providerRegistry = providerRegistry ?? createDefaultProviderRegistry(),
       externalToolService = externalToolService ?? ExternalToolService(),
       moduleRegistry = moduleRegistry ?? ModuleRegistry(),
       lifeOsAdapter = lifeOsAdapter ?? LifeOsAdapter(),
       modelDiscovery = modelDiscovery ?? ModelDiscoveryService();

  final CodeFusionDatabase db;
  final ProcessEngine processEngine;
  final GitEngine gitEngine;
  final ProviderRegistry providerRegistry;
  final ExternalToolService externalToolService;
  final ModuleRegistry moduleRegistry;
  final LifeOsAdapter lifeOsAdapter;
  final ModelDiscoveryService modelDiscovery;
  final PermissionBroker permissionBroker = PermissionBroker();
  bool _lifeosEnabled = false;
  IntelligenceMode _intelligenceMode = IntelligenceMode.standard;

  HttpServer? _server;
  final Set<WebSocketChannel> _clients = {};
  final List<HostEnvelope> _eventLog = [];
  int _nextSeq = 1;
  int _idCounter = 0;

  late final StreamSubscription<ProcessLogEvent> _logSub;
  late final StreamSubscription<(String, ProcessStatus)> _statusSub;

  int get port => _server!.port;

  Future<void> start({int port = 0}) async {
    await db.resetStaleWorkingConversations();
    _logSub = processEngine.logs.listen((event) {
      final redacted = event.copyWith(line: LogRedactor.redact(event.line));
      _emitEvent(HostMethods.eventRunnerLog, redacted.toJson());
    });
    _statusSub = processEngine.statusChanges.listen((entry) {
      _emitEvent(HostMethods.eventRunnerStatus, {
        'runnerId': entry.$1,
        'status': entry.$2.name,
      });
    });

    final wsHandler = webSocketHandler((WebSocketChannel channel, String? _) {
      _clients.add(channel);
      channel.stream.listen(
        (raw) => _handleMessage(channel, raw),
        onDone: () => _clients.remove(channel),
        onError: (_) => _clients.remove(channel),
      );
    });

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

    _server = await shelf_io.serve(
      cascade.handler,
      InternetAddress.loopbackIPv4,
      port,
    );
  }

  String _nextId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${++_idCounter}';

  void _emitEvent(String method, Map<String, Object?> payload) {
    final env = HostEnvelope(
      type: HostEnvelopeType.event,
      method: method,
      seq: _nextSeq++,
      payload: payload,
    );
    _eventLog.add(env);
    final encoded = jsonEncode(env.toJson());
    for (final client in _clients.toList()) {
      client.sink.add(encoded);
    }
  }

  Future<void> _handleMessage(WebSocketChannel channel, dynamic raw) async {
    final jsonMap = (jsonDecode(raw as String) as Map).cast<String, Object?>();
    final req = HostEnvelope.fromJson(jsonMap);
    if (req.type != HostEnvelopeType.request) return;

    if (req.method == HostMethods.eventsResume) {
      final afterSeq = (req.payload['afterSeq'] as int?) ?? 0;
      final missed = _eventLog.where((e) => (e.seq ?? 0) > afterSeq).toList();
      channel.sink.add(
        jsonEncode(
          HostEnvelope(
            type: HostEnvelopeType.response,
            method: req.method,
            requestId: req.requestId,
            payload: {'replayed': missed.length},
          ).toJson(),
        ),
      );
      for (final ev in missed) {
        channel.sink.add(jsonEncode(ev.toJson()));
      }
      return;
    }

    try {
      final payload = await _dispatch(req.method, req.payload);
      channel.sink.add(
        jsonEncode(
          HostEnvelope(
            type: HostEnvelopeType.response,
            method: req.method,
            requestId: req.requestId,
            payload: payload,
          ).toJson(),
        ),
      );
    } catch (e) {
      channel.sink.add(
        jsonEncode(
          HostEnvelope(
            type: HostEnvelopeType.error,
            method: req.method,
            requestId: req.requestId,
            payload: {'message': e.toString()},
          ).toJson(),
        ),
      );
    }
  }

  Future<Map<String, Object?>> _dispatch(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.hostPing:
        return {'ok': true, 'protocol': HostMethods.protocolVersion};

      case HostMethods.projectList:
        final list = await db.listProjects();
        return {'projects': list.map((e) => e.toJson()).toList()};

      case HostMethods.projectAdd:
        final rootPath = payload['rootPath'] as String;
        final now = DateTime.now().toUtc();
        final project = Project(
          id: _nextId('proj'),
          name: (payload['name'] as String?) ?? p.basename(rootPath),
          rootPath: rootPath,
          createdAt: now,
          updatedAt: now,
        );
        await db.upsertProject(project);
        await db.upsertConversation(
          Conversation(
            id: _nextId('conv'),
            projectId: project.id,
            title: 'New Conversation',
            provider: ProviderKind.claudeCode,
            createdAt: now,
            updatedAt: now,
          ),
        );
        _emitEvent(HostMethods.eventProjectUpdated, {
          'project': project.toJson(),
        });
        return {'project': project.toJson()};

      case HostMethods.projectRemove:
        final deleted = await db.deleteProject(payload['id'] as String);
        return {'deleted': deleted};

      case HostMethods.projectUpdate:
        final project = Project.fromJson(
          (payload['project'] as Map).cast<String, Object?>(),
        ).copyWith(updatedAt: DateTime.now().toUtc());
        await db.upsertProject(project);
        _emitEvent(HostMethods.eventProjectUpdated, {
          'project': project.toJson(),
        });
        return {'project': project.toJson()};

      case HostMethods.projectWorktrees:
      case HostMethods.gitCaptureBaseline:
      case HostMethods.gitGetChanges:
      case HostMethods.gitGetFileDiff:
      case HostMethods.gitLog:
      case HostMethods.gitCreateWorktree:
      case HostMethods.gitRemoveWorktree:
      case HostMethods.gitStage:
      case HostMethods.gitUnstage:
      case HostMethods.gitStageHunk:
      case HostMethods.gitStagedFiles:
      case HostMethods.gitCommit:
        return HostGitHandler(gitEngine: gitEngine).handle(method, payload);

      case HostMethods.conversationList:
        final convs = await db.listConversations(
          payload['projectId'] as String,
        );
        return {'conversations': convs.map((c) => c.toJson()).toList()};

      case HostMethods.conversationCreate:
        final now = DateTime.now().toUtc();
        final providerName =
            payload['provider'] as String? ?? ProviderKind.claudeCode.name;
        final conv = Conversation(
          id: _nextId('conv'),
          projectId: payload['projectId'] as String,
          title: payload['title'] as String,
          provider: ProviderKind.values.byName(providerName),
          worktreePath: payload['worktreePath'] as String?,
          createdAt: now,
          updatedAt: now,
        );
        await db.upsertConversation(conv);
        _emitEvent(HostMethods.eventConversationUpdated, {
          'conversation': conv.toJson(),
        });
        return {'conversation': conv.toJson()};

      case HostMethods.conversationUpdate:
        final conv = Conversation.fromJson(
          (payload['conversation'] as Map).cast<String, Object?>(),
        ).copyWith(updatedAt: DateTime.now().toUtc());
        await db.upsertConversation(conv);
        _emitEvent(HostMethods.eventConversationUpdated, {
          'conversation': conv.toJson(),
        });
        return {'conversation': conv.toJson()};

      case HostMethods.conversationDelete:
        final deleted = await db.deleteConversation(payload['id'] as String);
        return {'deleted': deleted};

      case HostMethods.conversationMessages:
        final msgs = await db.listMessages(payload['conversationId'] as String);
        return {'messages': msgs.map((m) => m.toJson()).toList()};

      case HostMethods.providerList:
        return {
          'providers': providerRegistry
              .listCapabilities()
              .map((c) => c.toJson())
              .toList(),
        };

      case HostMethods.providerModels:
        final kind = ProviderKind.values.byName(
          (payload['provider'] as String?) ?? ProviderKind.claudeCode.name,
        );
        final models = await modelDiscovery.discoverModels(kind);
        return {
          'models': [
            for (final m in models)
              {'id': m.id, 'label': m.label, 'levels': m.levels},
          ],
        };

      case HostMethods.conversationSwitchProvider:
        final conv = Conversation.fromJson(
          (payload['conversation'] as Map).cast<String, Object?>(),
        );
        final toProvider = ProviderKind.values.byName(
          payload['toProvider'] as String,
        );
        final handoff = ContextHandoffBuilder.buildHandoffPrompt(
          fromProvider: conv.provider,
          toProvider: toProvider,
          conversationTitle: conv.title,
          recentMessages: (payload['recentMessages'] as List? ?? const [])
              .cast<String>(),
          modifiedFiles: (payload['modifiedFiles'] as List? ?? const [])
              .cast<String>(),
          projectRules: payload['projectRules'] as String?,
        );
        final updated = conv.copyWith(
          provider: toProvider,
          nativeSessionId: null,
          model: payload['model'] as String?,
          updatedAt: DateTime.now().toUtc(),
        );
        await db.upsertConversation(updated);
        _emitEvent(HostMethods.eventConversationUpdated, {
          'conversation': updated.toJson(),
        });
        return {'conversation': updated.toJson(), 'handoffPrompt': handoff};

      case HostMethods.agentCancel:
        final cid = payload['conversationId'] as String;
        final kind = ProviderKind.values.byName(
          (payload['provider'] as String?) ?? ProviderKind.claudeCode.name,
        );
        await providerRegistry.get(kind)?.cancel(cid);
        return {'cancelled': true};

      case HostMethods.conversationSend:
        return HostAgentHandler(
          db: db,
          providerRegistry: providerRegistry,
          permissionBroker: permissionBroker,
          emitEvent: _emitEvent,
        ).sendConversationMessage(payload);

      case HostMethods.permissionRespond:
        final reqId = payload['requestId'] as String;
        final approved = payload['approved'] == true;
        permissionBroker.resolve(reqId, approved);
        return {'requestId': reqId, 'approved': approved};

      case HostMethods.layoutGet:
        final layoutJson = await db.getLayoutJson(payload['id'] as String);
        return {'layoutJson': layoutJson};

      case HostMethods.layoutSave:
        await db.saveLayoutJson(
          id: payload['id'] as String,
          name: (payload['name'] as String?) ?? 'default',
          layoutJson: payload['layoutJson'] as String,
          projectId: payload['projectId'] as String?,
        );
        return {'saved': true};

      case HostMethods.runnerList:
        final runners = await db.listRunners(payload['projectId'] as String);
        return {'runners': runners.map((r) => r.toJson()).toList()};

      case HostMethods.runnerSave:
        final runner = RunnerConfig.fromJson(
          (payload['runner'] as Map).cast<String, Object?>(),
        );
        await db.upsertRunner(runner);
        return {'runner': runner.toJson()};

      case HostMethods.runnerStart:
        var runner = RunnerConfig.fromJson(
          (payload['runner'] as Map).cast<String, Object?>(),
        );
        if (runner.workingDirectory == null ||
            runner.workingDirectory!.isEmpty) {
          final projs = await db.listProjects();
          final match = projs
              .where((p) => p.id == runner.projectId)
              .firstOrNull;
          if (match != null && Directory(match.rootPath).existsSync()) {
            runner = runner.copyWith(workingDirectory: match.rootPath);
          }
        }
        final handle = await processEngine.start(runner);
        return {'pid': handle.pid, 'status': handle.status.name};

      case HostMethods.runnerStop:
        await processEngine.stop(payload['runnerId'] as String);
        return {'stopped': true};

      case HostMethods.runnerExecuteAction:
        final executed = await processEngine.executeAction(
          payload['runnerId'] as String,
          payload['action'] as String,
        );
        return {'executed': executed};

      case HostMethods.moduleList:
        return {
          'modules': moduleRegistry
              .listModules()
              .map((m) => m.toJson())
              .toList(),
        };

      case HostMethods.flutterDevices:
        final devices = await moduleRegistry.listFlutterDevices();
        return {'devices': devices.map((d) => d.toJson()).toList()};

      case HostMethods.memoryList:
        final entries = await db.listMemory(
          projectId: payload['projectId'] as String?,
        );
        return {'entries': entries.map((e) => e.toJson()).toList()};

      case HostMethods.memorySave:
        final entry = MemoryEntry.fromJson(
          (payload['entry'] as Map).cast<String, Object?>(),
        );
        await db.upsertMemory(entry);
        return {'entry': entry.toJson()};

      case HostMethods.memoryDelete:
        final deleted = await db.deleteMemory(payload['id'] as String);
        return {'deleted': deleted};

      case HostMethods.memoryRetrieve:
        final entries = await db.retrieveRelevantMemory(
          query: payload['query'] as String? ?? '',
          projectId: payload['projectId'] as String?,
        );
        return {'entries': entries.map((e) => e.toJson()).toList()};

      case HostMethods.intelligenceStatus:
        final status = await lifeOsAdapter.detectStatus(
          enabled: _lifeosEnabled,
          mode: _intelligenceMode,
        );
        return {'status': status.toJson()};

      case HostMethods.intelligenceConfigure:
        _lifeosEnabled = payload['enabled'] == true;
        final modeName = payload['mode'] as String?;
        if (modeName != null) {
          _intelligenceMode = IntelligenceMode.values.byName(modeName);
        }
        final status = await lifeOsAdapter.detectStatus(
          enabled: _lifeosEnabled,
          mode: _intelligenceMode,
        );
        return {'status': status.toJson()};

      case HostMethods.pairingCreateOffer:
        return HostPairingHandler(db: db).createOffer(port);

      case HostMethods.pairingPairDevice:
        return HostPairingHandler(db: db).pairDevice(_nextId('dev'), payload);

      case HostMethods.pairingListDevices:
        return HostPairingHandler(db: db).listDevices();

      case HostMethods.pairingRevokeDevice:
        return HostPairingHandler(db: db).revokeDevice(payload['id'] as String);

      case HostMethods.externalToolOpen:
        final opened = await externalToolService.open(
          toolId: (payload['toolId'] as String?) ?? 'idea',
          targetPath: payload['targetPath'] as String,
          projectRoot: payload['projectRoot'] as String?,
          line: payload['line'] as int?,
          column: payload['column'] as int?,
        );
        return {'opened': opened};

      default:
        throw UnsupportedError('Unknown method: $method');
    }
  }

  Future<void> stop() async {
    await _logSub.cancel();
    await _statusSub.cancel();
    await processEngine.dispose();
    for (final c in _clients.toList()) {
      await c.sink.close();
    }
    await _server?.close(force: true);
  }
}
