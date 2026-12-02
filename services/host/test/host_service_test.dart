import 'dart:io';

import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/host_service.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

void main() {
  test('CodeFusionHostService manages projects, conversations, runners, and event resume', () async {
    final db = CodeFusionDatabase(NativeDatabase.memory());
    final host = CodeFusionHostService(db: db);
    await host.start();

    final client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    final events = <HostEnvelope>[];
    client.events.listen(events.add);

    await client.connect();
    final ping = await client.request(HostMethods.hostPing);
    expect(ping['ok'], isTrue);

    final project = await client.addProject('/tmp/sample_repo', name: 'Sample');
    expect(project.name, 'Sample');

    final projects = await client.listProjects();
    expect(projects.length, 1);

    final conv = await client.createConversation(
      projectId: project.id,
      title: 'Implement Host',
      provider: ProviderKind.codex,
    );
    expect(conv.provider, ProviderKind.codex);

    await client.disconnect();
    // Create another conversation via direct DB or second client while disconnected
    final client2 = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    await client2.connect();
    await client2.createConversation(
      projectId: project.id,
      title: 'Second Conv',
    );
    await client2.dispose();

    // Reconnect client1 and resume missed events
    await client.connect(resumeEvents: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      events.any((e) => e.method == HostMethods.eventConversationUpdated),
      isTrue,
    );

    // List providers and switch provider with context handoff
    final providers = await client.listProviders();
    expect(providers.length, 5);

    final switched = await client.switchProvider(
      conversation: conv.copyWith(nativeSessionId: 'old-codex-id'),
      toProvider: ProviderKind.antigravity,
      recentMessages: ['User: Implement Host'],
      modifiedFiles: ['services/host/lib/src/host_service.dart'],
    );
    expect(switched.conversation.provider, ProviderKind.antigravity);
    expect(switched.conversation.nativeSessionId, isNull);
    expect(switched.handoffPrompt, contains('codex to antigravity'));

    // List declarative modules and run a generic process
    final modules = await client.listModules();
    expect(modules.map((m) => m.id), containsAll(['flutter', 'custom', 'web']));

    final savedRunner = await client.saveRunner(
      RunnerConfig(
        id: 'run-echo',
        projectId: project.id,
        name: 'Echo Runner',
        executable: '/bin/echo',
        arguments: ['codefusion_runner_ok'],
      ),
    );
    await client.startRunner(savedRunner);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(events.any((e) => e.method == HostMethods.eventRunnerLog), isTrue);

    // Phase 6: Persistent memory and optional intelligence status
    await client.saveMemory(
      MemoryEntry(
        id: 'mem-1',
        projectId: project.id,
        scope: MemoryScope.projectDecision,
        title: 'Use Signals',
        content: 'Use SignalBuilder in Flutter widgets.',
        source: 'codefusion',
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    final memList = await client.listMemory(projectId: project.id);
    expect(memList.length, 1);
    expect(memList.first.title, 'Use Signals');

    final intel = await client.getIntelligenceStatus();
    expect(intel.frameworkId, 'lifeos');

    // Phase 7: Device pairing and revocation
    final offer = await client.createPairingOffer();
    expect(offer.offerUri, startsWith('codefusion://pair#offer='));

    final paired = await client.pairDevice(
      deviceName: 'Pixel 5',
      publicKeyB64: 'bW9iaWxlLXB1Yi1rZXk=',
    );
    expect(paired.revokedAt, isNull);

    await client.revokePairedDevice(paired.id);
    final devices = await client.listPairedDevices();
    expect(devices.single.revokedAt, isNotNull);

    // Conversation messages persist in SQLite across client queries
    await client.sendMessage(conv.id, 'Hello persistent world');
    final savedMsgs = await client.listConversationMessages(conv.id);
    expect(savedMsgs.length, 2);
    expect(savedMsgs.first.role, 'user');
    expect(savedMsgs.first.text, 'Hello persistent world');
    expect(savedMsgs.last.role, 'assistant');

    await client.dispose();
    await host.stop();
    await db.close();
  });

  test('CodeFusionHostService resolves worktree merge-base against main for committed diffs', () async {
    final tempRoot = await Directory.systemTemp.createTemp('cf_wt_test_');
    final mainRepo = Directory('${tempRoot.path}/main_repo');
    final worktreeDir = Directory('${tempRoot.path}/news-fix-high');
    await mainRepo.create();

    Future<void> git(String dir, List<String> args) async {
      final r = await Process.run('git', args, workingDirectory: dir);
      if (r.exitCode != 0) throw StateError('git $args failed: ${r.stderr}');
    }

    try {
      await git(mainRepo.path, ['init', '-b', 'main']);
      await git(mainRepo.path, ['config', 'user.email', 'test@codefusion.dev']);
      await git(mainRepo.path, ['config', 'user.name', 'Test']);
      await File('${mainRepo.path}/news.dart').writeAsString('final v = 1;\n');
      await git(mainRepo.path, ['add', 'news.dart']);
      await git(mainRepo.path, ['commit', '-m', 'Initial main']);

      await git(mainRepo.path, [
        'worktree',
        'add',
        '-b',
        'news-fix-high',
        worktreeDir.path,
      ]);
      await File('${worktreeDir.path}/news.dart')
          .writeAsString('final v = 2;\n');
      await git(worktreeDir.path, ['add', 'news.dart']);
      await git(worktreeDir.path, ['commit', '-m', 'Fix in worktree']);

      final db = CodeFusionDatabase(NativeDatabase.memory());
      final host = CodeFusionHostService(db: db);
      await host.start();
      final client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
      await client.connect();

      final baseline = await client.captureBaseline(
        assignmentId: 'wt-1',
        repositoryDir: worktreeDir.path,
        executionDir: worktreeDir.path,
      );
      final files = await client.getChangedFiles(
        baseline.executionDir,
        baseline.baseSha,
      );
      expect(files.length, 1);
      expect(files.first.path, 'news.dart');
      expect(files.first.additions, 1);
      expect(files.first.deletions, 1);

      await client.dispose();
      await host.stop();
      await db.close();
    } finally {
      await tempRoot.delete(recursive: true);
    }
  });

  test(
    'GitEngine captures baseline and untracked files on unborn repo',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'codefusion-unborn-',
      );
      try {
        await Process.run('git', ['init'], workingDirectory: tempDir.path);
        await File('${tempDir.path}/hello.dart')
            .writeAsString('void main() {}\n');
        await File('${tempDir.path}/icon.png')
            .writeAsBytes([0x89, 0x50, 0x4E, 0x47, 0xFF, 0x00]);

        final git = GitEngine();
        final baseline = await git.captureBaseline(
          assignmentId: 'unborn-1',
          repositoryDir: tempDir.path,
          executionDir: tempDir.path,
        );
        expect(baseline.baseSha, isNotEmpty);

        final files = await git.getChangedFiles(tempDir.path, baseline.baseSha);
        expect(files.length, 2);
        expect(
          files.map((f) => f.path),
          containsAll(['hello.dart', 'icon.png']),
        );

        final hunks = await git.getFileDiff(
          tempDir.path,
          baseline.baseSha,
          'hello.dart',
        );
        expect(hunks, isNotEmpty);

        await Process.run('git', [
          'config',
          'user.email',
          'test@codefusion.dev',
        ], workingDirectory: tempDir.path);
        await Process.run('git', [
          'config',
          'user.name',
          'Tester',
        ], workingDirectory: tempDir.path);

        await git.stageFiles(tempDir.path, ['hello.dart']);
        expect(await git.listStagedPaths(tempDir.path), ['hello.dart']);

        await git.unstageFiles(tempDir.path, ['hello.dart']);
        expect(await git.listStagedPaths(tempDir.path), isEmpty);

        await git.stageFiles(tempDir.path, const []);
        expect(
          await git.listStagedPaths(tempDir.path),
          containsAll(['hello.dart', 'icon.png']),
        );

        final sha = await git.commit(tempDir.path, 'Initial commit');
        expect(sha, isNotEmpty);
        expect(await git.listStagedPaths(tempDir.path), isEmpty);
      } finally {
        await tempDir.delete(recursive: true);
      }
    },
  );
}
