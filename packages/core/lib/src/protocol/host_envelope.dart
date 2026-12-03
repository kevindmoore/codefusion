import 'package:freezed_annotation/freezed_annotation.dart';

part 'host_envelope.freezed.dart';
part 'host_envelope.g.dart';

enum HostEnvelopeType { request, response, event, error }

abstract final class HostMethods {
  static const protocolVersion = '1.0';
  static const hostPing = 'host.ping';

  /// Must be the first request on a connection when the Host enforces an
  /// access token. Payload: `{'token': String}`.
  static const hostAuthenticate = 'host.authenticate';
  static const eventsResume = 'events.resume';
  static const hostLogTail = 'host.logTail';

  static const projectList = 'project.list';
  static const projectAdd = 'project.add';
  static const projectRemove = 'project.remove';
  static const projectUpdate = 'project.update';
  static const projectWorktrees = 'project.worktrees';

  static const conversationList = 'conversation.list';
  static const conversationCreate = 'conversation.create';
  static const conversationUpdate = 'conversation.update';
  static const conversationDelete = 'conversation.delete';
  static const conversationSend = 'conversation.send';
  static const conversationMessages = 'conversation.messages';
  static const conversationSwitchProvider = 'conversation.switchProvider';

  static const agentCancel = 'agent.cancel';
  static const providerList = 'provider.list';
  static const providerModels = 'provider.models';

  static const permissionRespond = 'permission.respond';

  static const layoutGet = 'layout.get';
  static const layoutSave = 'layout.save';

  static const gitCaptureBaseline = 'git.captureBaseline';
  static const gitGetChanges = 'git.getChanges';
  static const gitGetFileDiff = 'git.getFileDiff';
  static const gitCompareRevisions = 'git.compareRevisions';
  static const gitLog = 'git.log';
  static const gitCreateWorktree = 'git.createWorktree';
  static const gitRemoveWorktree = 'git.removeWorktree';
  static const gitStage = 'git.stage';
  static const gitUnstage = 'git.unstage';
  static const gitStageHunk = 'git.stageHunk';
  static const gitStagedFiles = 'git.stagedFiles';
  static const gitCommit = 'git.commit';

  static const fsList = 'fs.list';
  static const fsRead = 'fs.read';

  static const externalToolOpen = 'externalTool.open';

  static const runnerList = 'runner.list';
  static const runnerSave = 'runner.save';
  static const runnerStart = 'runner.start';
  static const runnerStop = 'runner.stop';
  static const runnerExecuteAction = 'runner.executeAction';

  static const moduleList = 'module.list';
  static const flutterDevices = 'flutter.devices';

  static const memoryList = 'memory.list';
  static const memorySave = 'memory.save';
  static const memoryDelete = 'memory.delete';
  static const memoryRetrieve = 'memory.retrieve';

  static const intelligenceStatus = 'intelligence.status';
  static const intelligenceConfigure = 'intelligence.configure';

  static const pairingCreateOffer = 'pairing.createOffer';
  static const pairingPairDevice = 'pairing.pairDevice';
  static const pairingListDevices = 'pairing.listDevices';
  static const pairingRevokeDevice = 'pairing.revokeDevice';

  static const eventProjectUpdated = 'project.updated';
  static const eventProjectRemoved = 'project.removed';
  static const eventConversationUpdated = 'conversation.updated';
  static const eventConversationDeleted = 'conversation.deleted';
  static const eventAgentDelta = 'agent.delta';
  static const eventAgentError = 'agent.error';
  static const eventPermissionRequested = 'permission.requested';
  static const eventRunnerLog = 'runner.log';
  static const eventRunnerStatus = 'runner.status';
}

@freezed
abstract class HostEnvelope with _$HostEnvelope {
  const factory HostEnvelope({
    required HostEnvelopeType type,
    required String method,
    String? requestId,
    int? seq,
    @Default(<String, Object?>{}) Map<String, Object?> payload,
  }) = _HostEnvelope;

  factory HostEnvelope.fromJson(Map<String, Object?> json) =>
      _$HostEnvelopeFromJson(json);
}
