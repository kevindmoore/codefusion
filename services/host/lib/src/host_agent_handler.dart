import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/agent_turn_reporter.dart';
import 'package:codefusion_host/src/agent_turn_stream.dart';
import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/provider_availability.dart';
import 'package:codefusion_host/src/routing/auto_turn_support.dart';
import 'package:codefusion_host/src/routing/turn_router.dart';
import 'package:codefusion_host/src/turn_attribution.dart';
import 'package:codefusion_host/src/turn_files_store.dart';
import 'package:codefusion_host/src/turn_queue.dart';
import 'package:codefusion_host/src/usage/claude_limits_store.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';

/// Handles `conversation.send`: saves the message, keeps one turn per
/// conversation (later messages wait), picks the provider (Auto routing)
/// and starts the turn. [AgentTurnStream] runs the provider's events.
class HostAgentHandler {
  HostAgentHandler({
    required this.db,
    required this.providerRegistry,
    required this.permissions,
    required this.emitEvent,
    this.gitEngine,
    this.buildTurnContext,
    this.turnRouter,
    ConversationTurnQueue? turnQueue,
    TurnFilesStore? turnFiles,
    FolderTurns? folderTurns,
    HostLog? log,
    ClaudeLimitsStore? claudeLimits,
    ProviderAvailability? availability,
    this.interruptTurn,
  }) : turnQueue = turnQueue ?? ConversationTurnQueue(),
       turnFiles = turnFiles ?? TurnFilesStore(null),
       folderTurns = folderTurns ?? FolderTurns(),
       log = log ?? HostLog.none(),
       claudeLimits = claudeLimits ?? ClaudeLimitsStore(),
       availability = availability ?? ProviderAvailability(providerRegistry);

  /// Where Claude's last 5-hour and weekly limits are kept.
  final ClaudeLimitsStore claudeLimits;

  /// Each conversation's last turn files, kept for the app to show again
  /// after a restart. Shared like [turnQueue].
  final TurnFilesStore turnFiles;

  /// Which turns are running in which folder, to tell when they overlap.
  /// Shared like [turnQueue].
  final FolderTurns folderTurns;

  /// Shared by every handler instance (one is made per request), so a message
  /// sent mid-turn finds the turn already running.
  final ConversationTurnQueue turnQueue;

  /// Which providers are installed, for Auto routing. Shared like
  /// [turnQueue] so the check is cached.
  final ProviderAvailability availability;

  /// Every error a turn reports is written here as well as sent to the app.
  final HostLog log;

  /// Stops [conversationId]'s running turn but keeps the messages waiting
  /// behind it. Used for "Send now" (`interrupt: true`); without it such a
  /// message just waits like any other.
  final Future<void> Function(String conversationId)? interruptTurn;

  late final _auto = AutoTurnSupport(db: db, emitEvent: emitEvent, log: log);
  late final _reporter = AgentTurnReporter(
    db: db,
    emitEvent: emitEvent,
    log: log,
    permissions: permissions,
  );
  late final _stream = AgentTurnStream(
    db: db,
    emitEvent: emitEvent,
    log: log,
    reporter: _reporter,
    permissions: permissions,
    turnQueue: turnQueue,
    turnFiles: turnFiles,
    folderTurns: folderTurns,
    claudeLimits: claudeLimits,
    gitEngine: gitEngine,
  );

  /// Picks model and effort when the conversation's model is Auto.
  final TurnRouter? turnRouter;

  final CodeFusionDatabase db;
  final ProviderRegistry providerRegistry;
  final HostPermissionHandler permissions;
  final void Function(String method, Map<String, Object?> payload) emitEvent;
  final GitEngine? gitEngine;

  /// Supplies LifeOS + memory context for a turn; `null` result means none.
  final Future<String?> Function({
    required String conversationId,
    required ProviderKind provider,
    required String workingDirectory,
    required String prompt,
  })?
  buildTurnContext;

  Future<Map<String, Object?>> sendConversationMessage(
    Map<String, Object?> payload,
  ) async {
    final convId = payload['conversationId'] as String;
    final text = payload['text'] as String;
    final execute = payload['executeProvider'] == true;
    final now = DateTime.now().toUtc();
    final clientId = payload['clientMessageId'] as String?;
    if (clientId != null && !turnQueue.firstDelivery(convId, clientId)) {
      // Already taken; the app resent it after a dropped connection.
      return {'accepted': true, 'duplicate': true};
    }

    final userMessage = ConversationMessage(
      id: 'user-${now.microsecondsSinceEpoch}',
      conversationId: convId,
      role: 'user',
      text: text,
      createdAt: now,
    );
    await db.appendMessage(userMessage);
    emitEvent(HostMethods.eventAgentDelta, {
      'conversationId': convId,
      'id': userMessage.id,
      'role': 'user',
      'text': text,
      'done': false,
    });

    if (!execute) {
      final reply = 'Received instruction: $text';
      await db.appendMessage(
        ConversationMessage(
          id: 'asst-${DateTime.now().microsecondsSinceEpoch}',
          conversationId: convId,
          role: 'assistant',
          text: reply,
          createdAt: DateTime.now().toUtc(),
        ),
      );
      emitEvent(HostMethods.eventAgentDelta, {
        'conversationId': convId,
        'role': 'assistant',
        'text': reply,
        'done': true,
      });
      return {'accepted': true};
    }

    // One turn per conversation. A message sent mid-turn waits; running both
    // at once shares one session and folder, and the first to finish would
    // mark the conversation done while the other is still working.
    // "Send now" (`interrupt`) goes first in line and stops the running
    // turn, so it starts as soon as that turn has ended.
    final stop = interruptTurn;
    if (turnQueue.isBusy(convId) &&
        payload['interrupt'] == true &&
        stop != null) {
      turnQueue.enqueueFirst(convId, payload);
      // Stop before any other await, so the running turn can't end on its
      // own first and hand this message a turn that is then stopped.
      final stopped = stop(convId);
      await _reporter.note(
        convId,
        'Stopped the current turn to send your new message now.',
      );
      await stopped;
      return {'accepted': true, 'streaming': true, 'interrupted': true};
    }
    if (turnQueue.isBusy(convId)) {
      final waiting = turnQueue.enqueue(convId, payload);
      await _reporter.note(
        convId,
        waiting == 1
            ? 'Queued: this message runs when the current turn finishes.'
            : 'Queued ($waiting waiting): runs after the turns ahead of it.',
      );
      return {'accepted': true, 'streaming': true, 'queued': true};
    }
    turnQueue.markBusy(convId);
    final finished = Completer<void>();
    try {
      await _beginTurn(payload, convId, text, finished, queued: false);
    } catch (e, st) {
      // Setup failed after the turn was marked working: record the failure
      // so the conversation is not left `working`, and run whatever was
      // queued meanwhile, even if recording the failure fails too.
      try {
        await _reporter.failTurn(convId, e, st);
      } finally {
        _startNext(convId);
      }
      rethrow;
    }
    unawaited(finished.future.whenComplete(() => _startNext(convId)));
    return {'accepted': true, 'streaming': true};
  }

  /// Starts the next waiting message, or frees the conversation.
  void _startNext(String convId) {
    final next = turnQueue.takeNext(convId);
    if (next == null) {
      turnQueue.markIdle(convId);
      return;
    }
    unawaited(_runQueued(convId, next));
  }

  Future<void> _runQueued(String convId, Map<String, Object?> payload) async {
    final finished = Completer<void>();
    try {
      await _beginTurn(
        payload,
        convId,
        payload['text'] as String,
        finished,
        queued: true,
      );
      await finished.future;
    } catch (e, st) {
      try {
        await _reporter.failTurn(convId, e, st);
      } catch (recordError, recordStack) {
        // Nobody awaits this turn; an escaping error would be unhandled.
        log.error(
          'turn',
          'could not record a failed turn',
          conversationId: convId,
          error: recordError.toString(),
          stack: recordStack,
        );
      }
    } finally {
      _startNext(convId);
    }
  }

  /// Sets up one turn and starts the provider. Returns once the provider is
  /// running; [finished] completes when the turn ends.
  Future<void> _beginTurn(
    Map<String, Object?> payload,
    String convId,
    String text,
    Completer<void> finished, {
    required bool queued,
  }) async {
    final providerName =
        (payload['provider'] as String?) ?? ProviderKind.claudeCode.name;
    var kind = ProviderKind.values.byName(providerName);
    final workingDir =
        (payload['workingDirectory'] as String?) ?? Directory.current.path;
    var model = payload['model'] as String?;
    var effort = payload['effort'] as String?;
    var nativeSessionId = payload['nativeSessionId'] as String?;
    if (queued) {
      // The turn ahead of this message may have started a session, or (under
      // Auto) moved the conversation to another provider, after the app sent
      // it. The stored conversation is the truth.
      final stored = await db.getConversation(convId);
      if (stored != null) {
        nativeSessionId =
            stored.nativeSessionId ??
            (stored.provider == kind ? nativeSessionId : null);
        kind = stored.provider;
      }
    }
    if (providerRegistry.get(kind) == null) {
      throw StateError('No adapter registered for ${kind.name}');
    }

    await _reporter.setStatus(convId, ConversationStatus.working);

    String? handoff;
    final router = turnRouter;
    final isAuto = model == RoutingDecision.autoModelId;
    if (isAuto) {
      model = null;
      effort = null;
      // A slash command belongs to the provider the conversation is on;
      // routing it elsewhere would run `/compact` on a session it can't see.
      if (router != null && SlashCommand.nameOf(text) == null) {
        final installed = await availability.snapshot();
        final earlier = await _auto.earlierRequest(convId);
        final decision = await router.decide(
          conversationId: convId,
          prompt: text,
          workingDirectory: workingDir,
          providerAvailable: installed,
          earlierRequest: earlier,
          takesOverConversation:
              earlier != null && kind != ProviderKind.openCode,
        );
        // Stop pressed while the router ran: the turn never starts (see
        // AgentTurnStream.run), so the conversation must stay where it is,
        // on its provider, with its session and no routing note.
        if (!turnQueue.isCancelled(convId)) {
          if (decision.provider != kind && !installed(decision.provider)) {
            // Fail before moving the conversation, which would drop its
            // session.
            throw StateError(
              'Auto chose ${decision.provider.name}, which is not installed '
              'on this Host',
            );
          }
          model = decision.model;
          effort = decision.effort;
          if (decision.provider != kind) {
            // The other provider can't resume this session; it starts a new
            // one with a summary of the conversation so far.
            handoff = await _auto.moveToProvider(
              convId,
              from: kind,
              to: decision.provider,
            );
            nativeSessionId = null;
            kind = decision.provider;
          }
          await _auto.announce(convId, decision);
        }
      }
    }
    final adapter = providerRegistry.get(kind)!;
    // Stop goes to the provider the Host chose, not the one the app sent.
    turnQueue.setProvider(convId, kind);

    // Whenever a turn starts without a provider session (e.g. after a manual
    // provider switch, or on a stateless provider like LM Studio), carry the
    // recent transcript forward so the model knows what was discussed.
    if (handoff == null && nativeSessionId == null) {
      handoff = await _auto.buildTranscriptHandoff(
        convId,
        to: kind,
        currentPrompt: text,
      );
    }

    final baseContext = await buildTurnContext?.call(
      conversationId: convId,
      provider: kind,
      workingDirectory: workingDir,
      prompt: text,
    );
    final protectedRules = await permissions.protectedRules();

    unawaited(
      _stream
          .run(
            (
              convId: convId,
              workingDir: workingDir,
              adapter: adapter,
              prompt: text,
              nativeSessionId: nativeSessionId,
              model: model,
              effort: effort,
              turnContext: [?baseContext, ?handoff].join('\n\n'),
              protectedRules: protectedRules,
            ),
            recordOutcome: ({required bool failed}) {
              if (isAuto) router?.recordOutcome(convId, failed: failed);
            },
          )
          .whenComplete(() {
            if (!finished.isCompleted) finished.complete();
          }),
    );
  }
}
