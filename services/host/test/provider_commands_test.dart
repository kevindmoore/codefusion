import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_host/src/provider_command_service.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// Counts lookups; fails or finds nothing on request.
class _CommandAdapter implements AiProviderAdapter, SlashCommandSource {
  _CommandAdapter(this.kind);

  final ProviderKind kind;
  final folders = <String>[];
  List<SlashCommand> result = const [SlashCommand(name: 'compact')];
  bool fail = false;

  @override
  Future<List<SlashCommand>> listCommands(String workingDirectory) async {
    folders.add(workingDirectory);
    if (fail) throw StateError('CLI broke');
    return result;
  }

  @override
  ProviderCapabilities get capabilities =>
      ProviderCapabilities(kind: kind, displayName: kind.name);

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) =>
      const Stream.empty();

  @override
  Future<void> cancel(String conversationId) async {}
}

/// A provider without slash commands.
class _PlainAdapter implements AiProviderAdapter {
  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
    kind: ProviderKind.lmStudio,
    displayName: 'LM Studio',
  );

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) =>
      const Stream.empty();

  @override
  Future<void> cancel(String conversationId) async {}
}

void main() {
  group('ProviderCommandService', () {
    late _CommandAdapter claude;
    late DateTime now;
    late ProviderCommandService service;

    setUp(() {
      claude = _CommandAdapter(ProviderKind.claudeCode);
      now = DateTime(2026, 12, 14, 12);
      service = ProviderCommandService(
        providerRegistry: ProviderRegistry()
          ..register(claude)
          ..register(_PlainAdapter()),
        now: () => now,
      );
    });

    test('asks the CLI once per folder until the list is old', () async {
      await service.commandsFor(ProviderKind.claudeCode, '/a');
      await service.commandsFor(ProviderKind.claudeCode, '/a');
      await service.commandsFor(ProviderKind.claudeCode, '/b');
      expect(claude.folders, ['/a', '/b']);

      now = now.add(const Duration(minutes: 11));
      final list = await service.commandsFor(ProviderKind.claudeCode, '/a');
      expect(claude.folders, ['/a', '/b', '/a']);
      expect(list.single.name, 'compact');
    });

    test('a failed or empty lookup is asked again next time', () async {
      claude.fail = true;
      expect(await service.commandsFor(ProviderKind.claudeCode, '/a'), isEmpty);
      claude
        ..fail = false
        ..result = const [];
      expect(await service.commandsFor(ProviderKind.claudeCode, '/a'), isEmpty);
      claude.result = const [SlashCommand(name: 'goal')];
      final list = await service.commandsFor(ProviderKind.claudeCode, '/a');
      expect(list.single.name, 'goal');
      expect(claude.folders, hasLength(3));
    });

    test('a provider without commands lists none', () async {
      expect(await service.commandsFor(ProviderKind.lmStudio, '/a'), isEmpty);
      expect(await service.commandsFor(ProviderKind.codex, '/a'), isEmpty);
    });
  });

  group('provider.commands', () {
    late CodeFusionDatabase db;
    late CodeFusionHostService host;
    late HostClient client;
    late _CommandAdapter claude;
    late Directory project;

    setUp(() async {
      project = await Directory.systemTemp.createTemp('cf-commands-');
      db = CodeFusionDatabase(NativeDatabase.memory());
      claude = _CommandAdapter(ProviderKind.claudeCode)
        ..result = const [
          SlashCommand(
            name: 'compact',
            description: 'Free up context',
            argumentHint: '<instructions>',
          ),
        ];
      host = CodeFusionHostService(
        db: db,
        providerRegistry: ProviderRegistry()..register(claude),
      );
      await host.start();
      client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
      await client.connect();
    });

    tearDown(() async {
      await client.dispose();
      await host.stop();
      await db.close();
    });

    test('lists the commands in a project folder', () async {
      await client.addProject(project.path);
      final list = await client.listProviderCommands(
        ProviderKind.claudeCode,
        project.path,
      );
      expect(list, const [
        SlashCommand(
          name: 'compact',
          description: 'Free up context',
          argumentHint: '<instructions>',
        ),
      ]);
    });

    test('refuses a folder outside the projects', () async {
      await expectLater(
        client.listProviderCommands(ProviderKind.claudeCode, '/etc'),
        throwsA(anything),
      );
      expect(claude.folders, isEmpty);
    });
  });
}
