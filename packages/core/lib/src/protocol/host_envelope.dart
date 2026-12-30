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

  /// The slash commands a provider offers in a project folder.
  static const providerCommands = 'provider.commands';

  /// Every provider's account limits, read live where the provider allows.
  static const providerUsage = 'provider.usage';

  static const permissionRespond = 'permission.respond';

  /// Prompts still waiting for the user, as their `permission.requested`
  /// payloads: a client that connects while one is open (a phone the OS
  /// suspended) never saw the event.
  static const permissionPending = 'permission.pending';
  static const permissionRulesList = 'permission.rules.list';
  static const permissionRulesDelete = 'permission.rules.delete';

  /// `{'projectIds'}`: the projects in danger mode, whose requests the
  /// Host approves without asking (never `rm -rf` or a question).
  static const permissionDangerList = 'permission.danger.list';

  /// `{'projectId', 'enabled'}`: turns danger mode on or off.
  static const permissionDangerSet = 'permission.danger.set';

  static const layoutGet = 'layout.get';
  static const layoutSave = 'layout.save';

  static const gitCaptureBaseline = 'git.captureBaseline';
  static const gitGetChanges = 'git.getChanges';
  static const gitGetFileDiff = 'git.getFileDiff';

  /// A changed image's before/after bytes (base64), for the Diff panel.
  static const gitFileImages = 'git.fileImages';
  static const gitCompareRevisions = 'git.compareRevisions';
  static const gitLog = 'git.log';
  static const gitCreateWorktree = 'git.createWorktree';
  static const gitRemoveWorktree = 'git.removeWorktree';

  /// The local branches of a worktree's repository, newest first.
  static const gitBranches = 'git.branches';

  /// Makes a branch from the worktree's current commit and switches to it.
  static const gitCreateBranch = 'git.createBranch';

  /// Switches a worktree to an existing local branch.
  static const gitSwitchBranch = 'git.switchBranch';
  static const gitStage = 'git.stage';
  static const gitUnstage = 'git.unstage';
  static const gitStageHunk = 'git.stageHunk';
  static const gitStagedFiles = 'git.stagedFiles';
  static const gitCommit = 'git.commit';

  /// Has AI write a commit message for the staged changes, or for all
  /// uncommitted ones when nothing is staged. Commits nothing. Payload:
  /// `{'executionDir', 'notes'}`; returns `{'message'}`.
  static const gitSuggestCommitMessage = 'git.suggestCommitMessage';
  static const gitPush = 'git.push';

  static const fsList = 'fs.list';
  static const fsRead = 'fs.read';

  /// Finds the file a chat reply names, which may be shortened. Payload:
  /// `{'dirPath', 'name'}`; returns `{'paths'}`, absolute.
  static const fsFind = 'fs.find';

  /// A text file's exact content for editing, with its modified time.
  static const fsReadText = 'fs.readText';

  /// Saves an edited text file, refusing if it changed since it was read.
  static const fsWriteText = 'fs.writeText';

  /// Copies a file from a client that is not on the Host's machine (a
  /// phone) onto the Host, so an agent can read it. Payload:
  /// `{'conversationId', 'fileName', 'dataBase64'}`; returns `{'path'}`,
  /// the absolute path on the Host.
  static const attachmentUpload = 'attachment.upload';

  static const externalToolOpen = 'externalTool.open';

  static const runnerList = 'runner.list';
  static const runnerSave = 'runner.save';
  static const runnerStart = 'runner.start';
  static const runnerStop = 'runner.stop';
  static const runnerExecuteAction = 'runner.executeAction';
  static const runnerDelete = 'runner.delete';
  static const setupStatus = 'setup.status';
  static const setupComplete = 'setup.complete';

  /// `{'id'}`: runs the vendor installer for a setup row, streaming its
  /// output as [eventSetupInstallOutput]. Answers when it ends:
  /// `{'exitCode', 'cancelled', 'item': SetupItem JSON, 'signIn'}`.
  static const setupInstall = 'setup.install';

  /// `{'id'}`: stops a running [setupInstall].
  static const setupInstallCancel = 'setup.installCancel';
  static const runnerStatuses = 'runner.statuses';

  /// Shells in a project's folder. Open payload: `{'projectId', 'cols',
  /// 'rows'}`; the others take `'terminalId'` plus `'data'` (input) or
  /// `'cols'`/`'rows'` (resize). List returns each shell with its recent
  /// output so a reconnecting app can redraw it.
  static const terminalOpen = 'terminal.open';
  static const terminalInput = 'terminal.input';
  static const terminalResize = 'terminal.resize';
  static const terminalClose = 'terminal.close';
  static const terminalClear = 'terminal.clear';
  static const terminalList = 'terminal.list';

  static const moduleList = 'module.list';
  static const flutterDevices = 'flutter.devices';

  static const memoryList = 'memory.list';
  static const memorySave = 'memory.save';
  static const memoryDelete = 'memory.delete';
  static const memoryRetrieve = 'memory.retrieve';

  static const intelligenceStatus = 'intelligence.status';
  static const intelligenceConfigure = 'intelligence.configure';

  static const routerGetConfig = 'router.getConfig';
  static const routerSaveConfig = 'router.saveConfig';
  static const routerTest = 'router.test';
  static const routerListModels = 'router.listModels';
  static const routerLocalModels = 'router.localModels';

  /// Whether Auto can run: `{'autoAvailable', 'backend', 'routerModel',
  /// 'reason'?}`. The app offers Auto only when it is available.
  static const routerStatus = 'router.status';

  static const pairingCreateOffer = 'pairing.createOffer';
  static const pairingPairDevice = 'pairing.pairDevice';
  static const pairingListDevices = 'pairing.listDevices';
  static const pairingRevokeDevice = 'pairing.revokeDevice';

  /// Phone access: the Host's public key, Wi-Fi addresses and relay status.
  static const remoteGetInfo = 'remote.getInfo';

  /// `{'lanEnabled'?, 'lanPort'?, 'relayUrl'?}`: turns phone access paths on
  /// or off. Returns the same shape as [remoteGetInfo].
  static const remoteConfigure = 'remote.configure';

  static const eventProjectUpdated = 'project.updated';
  static const eventProjectRemoved = 'project.removed';
  static const eventConversationUpdated = 'conversation.updated';
  static const eventConversationDeleted = 'conversation.deleted';
  static const eventAgentDelta = 'agent.delta';
  static const eventAgentError = 'agent.error';

  /// `{'conversationId', 'usage': UsageSnapshot JSON}`: context size and
  /// subscription limits reported by a provider.
  static const eventAgentUsage = 'agent.usage';
  static const eventPermissionRequested = 'permission.requested';

  /// `{'requestId', 'conversationId'}`: a prompt was answered (by any client),
  /// or abandoned. Every client drops its card so none is left stale.
  static const eventPermissionResolved = 'permission.resolved';

  /// `{'projectId', 'enabled'}`: some client changed danger mode.
  static const eventPermissionDangerChanged = 'permission.danger.changed';
  static const eventRunnerLog = 'runner.log';
  static const eventRunnerStatus = 'runner.status';

  /// `{'terminalId', 'data'}`: raw terminal output, escape codes included.
  static const eventTerminalOutput = 'terminal.output';

  /// `{'id', 'text'}`: output from a running [setupInstall].
  static const eventSetupInstallOutput = 'setup.installOutput';

  /// `{'terminalId', 'exitCode'}`: the shell ended.
  static const eventTerminalExit = 'terminal.exit';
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
