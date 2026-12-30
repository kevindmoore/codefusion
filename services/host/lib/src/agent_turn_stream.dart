import 'dart:async';
import 'dart:convert';

import 'package:codefusion_host/src/agent_turn_reporter.dart';
import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/turn_attribution.dart';
import 'package:codefusion_host/src/turn_files_store.dart';
import 'package:codefusion_host/src/turn_queue.dart';
import 'package:codefusion_host/src/turn_reply_text.dart';
import 'package:codefusion_host/src/usage/claude_limits_store.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';

/// What one turn runs: the provider, where, and with what.
typedef AgentTurnPlan = ({
  String convId,
  String workingDir,
  AiProviderAdapter adapter,
  String prompt,
  String? nativeSessionId,
  String? model,
  String? effort,
  String turnContext,
  List<String> protectedRules,
});

/// Runs one turn's provider stream: records the git baseline, starts the
/// provider (unless Stop was pressed during setup), and turns each event
/// into messages, status changes and app events. Every way a turn can end
/// (completed, failed, stopped, crashed, or a stream that just closes)
/// leaves the conversation out of `working`.
class AgentTurnStream {
  AgentTurnStream({
    required this.db,
    required this.emitEvent,
    required this.log,
    required this.reporter,
    required this.permissions,
    required this.turnQueue,
    required this.turnFiles,
    required this.folderTurns,
    required this.claudeLimits,
    this.gitEngine,
  });

  final CodeFusionDatabase db;
  final void Function(String method, Map<String, Object?> payload) emitEvent;
  final HostLog log;
  final AgentTurnReporter reporter;
  final HostPermissionHandler permissions;
  final ConversationTurnQueue turnQueue;
  final TurnFilesStore turnFiles;
  final FolderTurns folderTurns;
  final ClaudeLimitsStore claudeLimits;
  final GitEngine? gitEngine;

  static const _terminal = {
    AgentEventKind.completed,
    AgentEventKind.failed,
    AgentEventKind.cancelled,
  };

  /// Runs the turn to its end. [recordOutcome] hears whether it failed (a
  /// stopped turn is neither).
  Future<void> run(
    AgentTurnPlan plan, {
    required void Function({required bool failed}) recordOutcome,
  }) async {
    final convId = plan.convId;
    final workingDir = plan.workingDir;
    final adapter = plan.adapter;
    final reply = TurnReplyText(
      wholeMessages: TurnReplyText.sendsWholeMessages(
        adapter.capabilities.kind,
      ),
    );
    var toolErrors = 0;
    var ended = false;
    var cancelSent = false;
    // Permission prompts still waiting for the user.
    final asks = <Future<void>>{};
    GitBaseline? turnBaseline;
    var beforeMap = <String, String>{};
    final git = gitEngine;
    if (git != null) {
      try {
        turnBaseline = await git.captureBaseline(
          assignmentId: 'turn-$convId',
          repositoryDir: workingDir,
          executionDir: workingDir,
        );
        final beforeFiles = await git.getChangedFiles(
          workingDir,
          turnBaseline.baseSha,
        );
        beforeMap = {
          for (final f in beforeFiles)
            f.path: GitEngine.changeFingerprint(workingDir, f),
        };
      } catch (_) {
        turnBaseline = null;
      }
    }
    // Other chats may edit this folder while this turn runs.
    final claim = folderTurns.begin(workingDir);

    // The files this turn changed, as JSON; empty when it changed none.
    // Null when that can't be known (not a git folder, git failed), so the
    // app doesn't mistake "unknown" for "nothing changed".
    Future<List<Map<String, Object?>>?> turnChangedFiles() async {
      if (git == null || turnBaseline == null) return null;
      try {
        final after = await git.getChangedFiles(
          workingDir,
          turnBaseline.baseSha,
        );
        final window = [
          for (final f in after)
            if (beforeMap[f.path] != GitEngine.changeFingerprint(workingDir, f))
              f,
        ];
        final files = [for (final f in claim.attribute(window)) f.toJson()];
        // A conversation deleted mid-turn must not come back here.
        if (await db.getConversation(convId) == null) return null;
        turnFiles.set(convId, files);
        return files;
      } catch (_) {
        return null;
      }
    }

    Future<void> stopped() async {
      ended = true;
      // A prompt denied by the Stop sets the status back to `working` once
      // it settles; let that happen first, so the turn ends `idle`.
      if (asks.isNotEmpty) {
        await Future.wait(asks.toList())
            .timeout(const Duration(seconds: 5))
            .catchError((_) => const <void>[]);
      }
      await reporter.stopped(
        convId,
        partialReply: reply.text,
        moreWaiting: turnQueue.waitingCount(convId) > 0,
        turnChangedFiles: await turnChangedFiles(),
      );
    }

    // Last turn's files are stale the moment a new turn starts.
    turnFiles.remove(convId);

    try {
      // Stop pressed while the turn was being set up: there is no process
      // to kill, so the turn must not start at all. No `await` between this
      // check and `runTurn`, so a Stop cannot slip in between.
      if (turnQueue.isCancelled(convId)) {
        await stopped();
        return;
      }
      final stream = adapter.runTurn(
        ProviderTurnRequest(
          conversationId: convId,
          workingDirectory: workingDir,
          prompt: plan.prompt,
          nativeSessionId: plan.nativeSessionId,
          model: plan.model,
          effort: plan.effort,
          systemPromptAppend: plan.turnContext.isEmpty
              ? null
              : plan.turnContext,
          protectedRules: plan.protectedRules,
          onPermissionRequest: (reqId, toolName, desc) async {
            // A Stop denies this conversation's prompts (see cancelTurn).
            if (turnQueue.isCancelled(convId)) return false;
            permissions.broker.bind(reqId, convId);
            try {
              final conv = await db.getConversation(convId);
              return await permissions.decide(
                toolName: toolName,
                description: desc,
                projectId: conv?.projectId,
                workingDirectory: workingDir,
                ask: (s) {
                  final asked = reporter.askUser(
                    convId,
                    reqId,
                    toolName,
                    desc,
                    s,
                  );
                  final settled = asked.then<void>((_) {}, onError: (_) {});
                  asks.add(settled);
                  unawaited(settled.whenComplete(() => asks.remove(settled)));
                  return asked;
                },
              );
            } finally {
              permissions.broker.unbind(reqId);
            }
          },
          onQuestion: (reqId, input) async {
            // A Stop declines this conversation's questions too.
            if (turnQueue.isCancelled(convId)) return null;
            permissions.broker.bind(reqId, convId);
            try {
              final asked = reporter.askQuestions(
                convId,
                reqId,
                ClaudeCodeAdapter.askUserQuestionTool,
                jsonEncode(input),
              );
              final settled = asked.then<void>((_) {}, onError: (_) {});
              asks.add(settled);
              unawaited(settled.whenComplete(() => asks.remove(settled)));
              return await asked;
            } finally {
              permissions.broker.unbind(reqId);
            }
          },
        ),
      );
      await for (final event in stream) {
        // A Stop that reached the adapter before its process existed.
        if (!cancelSent &&
            turnQueue.isCancelled(convId) &&
            !_terminal.contains(event.kind)) {
          cancelSent = true;
          unawaited(adapter.cancel(convId));
        }
        switch (event.kind) {
          case AgentEventKind.sessionBound when event.nativeSessionId != null:
            await db.updateConversationSession(
              convId,
              nativeSessionId: event.nativeSessionId,
            );
            emitEvent(HostMethods.eventAgentDelta, {
              'conversationId': convId,
              'nativeSessionId': event.nativeSessionId,
              'done': false,
            });
          case AgentEventKind.usage when event.usage != null:
            emitEvent(HostMethods.eventAgentUsage, {
              'conversationId': convId,
              'usage': event.usage,
            });
            // Kept for the usage pop-up between Claude replies.
            unawaited(claudeLimits.record(event.usage!));
          case AgentEventKind.toolCall:
            reply.toolCalled();
            claim.noteToolCall(event.toolName, event.toolInput);
            await db.appendMessage(
              ConversationMessage(
                id: 'tool-${DateTime.now().microsecondsSinceEpoch}',
                conversationId: convId,
                role: 'tool',
                text: 'Used tool: ${event.toolName ?? 'tool'}',
                toolDetails: event.toolInput,
                createdAt: DateTime.now().toUtc(),
              ),
            );
            emitEvent(HostMethods.eventAgentDelta, {
              'conversationId': convId,
              'role': 'tool',
              'toolName': event.toolName,
              'toolInput': event.toolInput,
              'done': false,
            });
          case AgentEventKind.toolError:
            toolErrors++;
            _toolError(convId, event);
          case AgentEventKind.textDelta when event.text != null:
            final gap = reply.add(event.text!);
            emitEvent(HostMethods.eventAgentDelta, {
              'conversationId': convId,
              'role': 'assistant',
              'text': '$gap${event.text}',
              'done': false,
            });
          case AgentEventKind.completed:
            ended = true;
            await _completed(convId, reply.text, toolErrors);
            recordOutcome(failed: false);
            final files = await turnChangedFiles();
            await reporter.files.record(convId, files);
            emitEvent(HostMethods.eventAgentDelta, {
              'conversationId': convId,
              'role': 'assistant',
              'status': _endStatus(convId).name,
              'text': '',
              'done': true,
              'turnChangedFiles': ?files,
            });
          case AgentEventKind.cancelled:
            await stopped();
          case AgentEventKind.failed:
            if (turnQueue.isCancelled(convId)) {
              await stopped();
              break;
            }
            ended = true;
            recordOutcome(failed: true);
            await _failed(
              convId,
              event.errorMessage ?? 'unknown',
              await turnChangedFiles(),
            );
          default:
            break;
        }
        // The turn has ended; anything after it would end it a second time.
        if (_terminal.contains(event.kind)) break;
      }
      if (!ended) {
        // The stream closed without saying how the turn ended.
        if (turnQueue.isCancelled(convId)) {
          await stopped();
        } else {
          recordOutcome(failed: true);
          await reporter.failTurn(
            convId,
            StateError('The provider ended the turn without a result'),
            StackTrace.current,
            turnChangedFiles: await turnChangedFiles(),
          );
        }
      }
    } catch (e, st) {
      if (turnQueue.isCancelled(convId)) {
        if (!ended) await stopped();
      } else {
        recordOutcome(failed: true);
        await reporter.failTurn(
          convId,
          e,
          st,
          turnChangedFiles: await turnChangedFiles(),
        );
      }
    } finally {
      claim.end();
    }
  }

  /// With another message waiting, the conversation is still busy: showing
  /// it as done would be wrong for the moment before the next turn starts.
  ConversationStatus _endStatus(String convId) =>
      turnQueue.waitingCount(convId) > 0
      ? ConversationStatus.working
      : ConversationStatus.completed;

  Future<void> _completed(String convId, String reply, int toolErrors) async {
    if (reply.isNotEmpty) {
      await db.appendMessage(
        ConversationMessage(
          id: 'asst-${DateTime.now().microsecondsSinceEpoch}',
          conversationId: convId,
          role: 'assistant',
          text: reply,
          createdAt: DateTime.now().toUtc(),
        ),
      );
    }
    await db.updateConversationSession(convId, status: _endStatus(convId));
    if (toolErrors > 0) {
      log.info(
        'turn',
        'completed after $toolErrors tool error(s) the agent worked past '
            '[conversation $convId]',
      );
    }
  }

  Future<void> _failed(
    String convId,
    String rawErr,
    List<Map<String, Object?>>? files,
  ) async {
    final errNow = DateTime.now().toUtc();
    final errText = 'Error: $rawErr';
    await db.appendMessage(
      ConversationMessage(
        id: 'err-${errNow.microsecondsSinceEpoch}',
        conversationId: convId,
        role: 'assistant',
        text: errText,
        createdAt: errNow,
      ),
    );
    await reporter.files.record(convId, files);
    await db.updateConversationSession(
      convId,
      status: ConversationStatus.failed,
    );
    reporter.reportError(
      convId,
      errNow,
      title: 'Agent turn failed',
      message: rawErr,
      kind: 'turn',
    );
    emitEvent(HostMethods.eventAgentDelta, {
      'conversationId': convId,
      'role': 'assistant',
      'status': ConversationStatus.failed.name,
      'text': errText,
      'done': true,
      // A failed turn may still have edited files before it broke.
      'turnChangedFiles': ?files,
    });
  }

  void _toolError(String convId, AgentEvent event) {
    final msg = event.errorMessage ?? 'Tool execution failed';
    final lower = msg.toLowerCase();
    final isPermDenied =
        lower.contains('permission denied') ||
        lower.contains('denied in codefusion');
    final tool = event.toolName;
    final title = tool != null && tool.isNotEmpty
        ? (isPermDenied ? 'Permission denied: $tool' : 'Tool error: $tool')
        : (isPermDenied ? 'Permission denied' : 'Execution error');
    reporter.reportError(
      convId,
      DateTime.now().toUtc(),
      title: title,
      message: msg,
      kind: 'tool',
      toolName: tool,
      toolInput: event.toolInput,
      denied: isPermDenied,
    );
  }
}
