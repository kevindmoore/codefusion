import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/host_agent_handler.dart';
import 'package:codefusion_host/src/host_conversation_handler.dart';
import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:codefusion_host/src/provider_availability.dart';
import 'package:codefusion_host/src/turn_files_store.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

class _RecordingAdapter implements AiProviderAdapter {
  _RecordingAdapter(
    this.kind, {
    this.supportsResume = true,
    this.reply = 'Acknowledged.',
  });

  final ProviderKind kind;
  final bool supportsResume;
  final String reply;
  final requests = <ProviderTurnRequest>[];

  @override
  ProviderCapabilities get capabilities => ProviderCapabilities(
    kind: kind,
    displayName: kind.name,
    supportsResume: supportsResume,
  );

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) {
    requests.add(request);
    final id = request.conversationId;
    final c = StreamController<AgentEvent>();
    () async {
      await null;
      if (supportsResume) {
        c.add(
          AgentEvent(
            conversationId: id,
            kind: AgentEventKind.sessionBound,
            nativeSessionId: '${kind.name}-session-1',
          ),
        );
      }
      c.add(
        AgentEvent(
          conversationId: id,
          kind: AgentEventKind.textDelta,
          text: reply,
        ),
      );
      c.add(AgentEvent(conversationId: id, kind: AgentEventKind.completed));
      await c.close();
    }();
    return c.stream;
  }

  @override
  Future<void> cancel(String conversationId) async {}
}

Future<void> _waitUntil(bool Function() cond) async {
  for (var i = 0; i < 300 && !cond(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(cond(), isTrue, reason: 'timed out waiting for turn to finish');
}

void main() {
  late CodeFusionDatabase db;
  late Directory tempDir;
  late _RecordingAdapter claude;
  late _RecordingAdapter codex;
  late _RecordingAdapter lmStudio;
  late HostAgentHandler agent;
  late HostConversationHandler convs;
  var seq = 0;

  setUp(() {
    seq = 0;
    tempDir = Directory.systemTemp.createTempSync('cf_handoff_test_');
    db = CodeFusionDatabase(NativeDatabase.memory());
    claude = _RecordingAdapter(
      ProviderKind.claudeCode,
      reply: 'I found the bug in lib/main.dart.',
    );
    codex = _RecordingAdapter(
      ProviderKind.codex,
      reply: 'Continuing in Codex.',
    );
    lmStudio = _RecordingAdapter(
      ProviderKind.lmStudio,
      supportsResume: false,
      reply: 'Continuing locally.',
    );
    final registry = ProviderRegistry()
      ..register(claude)
      ..register(codex)
      ..register(lmStudio);
    final turnFiles = TurnFilesStore(null);
    agent = HostAgentHandler(
      db: db,
      providerRegistry: registry,
      availability: ProviderAvailability(registry),
      gitEngine: GitEngine(),
      permissions: HostPermissionHandler(
        store: PermissionStore(null),
        userSettings: () => const {},
      ),
      turnFiles: turnFiles,
      emitEvent: (_, _) {},
      log: HostLog.none(),
    );
    convs = HostConversationHandler(
      db: db,
      emitEvent: (_, _) {},
      nextId: (p) => '$p-${++seq}',
      turnFiles: turnFiles,
    );
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<Conversation> createChat(ProviderKind provider) async {
    final res = await convs.handle(HostMethods.conversationCreate, {
      'projectId': 'p1',
      'title': 'Fix login bug',
      'provider': provider.name,
    });
    return Conversation.fromJson(
      (res['conversation'] as Map).cast<String, Object?>(),
    );
  }

  test('a new Claude chat with no model chosen starts on Opus', () async {
    expect((await createChat(ProviderKind.claudeCode)).model, 'opus');
    // Other providers keep their own default.
    expect((await createChat(ProviderKind.codex)).model, isNull);
  });

  Future<void> sendAndWait(
    Conversation conv,
    String text, {
    ProviderKind? provider,
  }) async {
    await agent.sendConversationMessage({
      'conversationId': conv.id,
      'text': text,
      'executeProvider': true,
      'provider': (provider ?? conv.provider).name,
      'workingDirectory': tempDir.path,
      'nativeSessionId': conv.nativeSessionId,
    });
    await _waitUntil(() => !agent.turnQueue.isBusy(conv.id));
  }

  test('manual provider switch carries prior conversation context to the new provider', () async {
    final chat = await createChat(ProviderKind.claudeCode);

    // Turn 1 on Claude (fresh chat -> no handoff needed).
    await sendAndWait(chat, 'Please investigate the login crash.');
    expect(claude.requests, hasLength(1));
    expect(claude.requests.single.systemPromptAppend, isNull);

    // Turn 2 on Claude with nativeSessionId -> resumed, no redundant handoff.
    final afterTurn1 = (await db.getConversation(chat.id))!;
    expect(afterTurn1.nativeSessionId, 'claudeCode-session-1');
    await sendAndWait(afterTurn1, 'Can you check the stack trace too?');
    expect(claude.requests, hasLength(2));
    expect(claude.requests.last.systemPromptAppend, isNull);

    // User switches manually to Codex (clears nativeSessionId).
    final switchedRes = await convs.handle(
      HostMethods.conversationSwitchProvider,
      {
        'conversation': afterTurn1.toJson(),
        'toProvider': ProviderKind.codex.name,
      },
    );
    final switched = Conversation.fromJson(
      (switchedRes['conversation'] as Map).cast<String, Object?>(),
    );
    expect(switched.nativeSessionId, isNull);

    // Turn 3 on Codex -> must include prior messages in systemPromptAppend.
    await sendAndWait(switched, 'Now write a fix for that crash.');
    expect(codex.requests, hasLength(1));
    final context = codex.requests.single.systemPromptAppend;
    expect(context, isNotNull);
    expect(context, contains('Please investigate the login crash.'));
    expect(context, contains('I found the bug in lib/main.dart.'));
    expect(context, contains('Can you check the stack trace too?'));
    // Current prompt should not be duplicated inside the handoff block.
    expect(context, isNot(contains('Now write a fix for that crash.')));
  });

  test('stateless provider (supportsResume: false) receives prior context on follow-up turns', () async {
    final chat = await createChat(ProviderKind.lmStudio);

    await sendAndWait(chat, 'My favorite color is teal.');
    expect(lmStudio.requests, hasLength(1));
    expect(lmStudio.requests.single.systemPromptAppend, isNull);

    final updated = (await db.getConversation(chat.id))!;
    await sendAndWait(updated, 'What is my favorite color?');
    expect(lmStudio.requests, hasLength(2));
    final context = lmStudio.requests.last.systemPromptAppend;
    expect(context, isNotNull);
    expect(context, contains('My favorite color is teal.'));
    expect(context, contains('Continuing locally.'));
    expect(context, isNot(contains('What is my favorite color?')));
  });
}
