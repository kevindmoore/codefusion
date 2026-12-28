import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// Edits files in the project during a turn, then ends it as [end] says.
class _EditingAdapter implements AiProviderAdapter {
  _EditingAdapter(this.edit, {this.fail = false});

  final void Function(String dir) edit;
  final bool fail;

  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
    kind: ProviderKind.claudeCode,
    displayName: 'Editing',
  );

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) async* {
    edit(request.workingDirectory);
    yield AgentEvent(
      conversationId: request.conversationId,
      kind: fail ? AgentEventKind.failed : AgentEventKind.completed,
      errorMessage: fail ? 'boom' : null,
    );
  }

  @override
  Future<void> cancel(String conversationId) async {}
}

void git(String dir, List<String> args) {
  final r = Process.runSync('git', args, workingDirectory: dir);
  if (r.exitCode != 0) fail('git ${args.join(' ')}: ${r.stderr}');
}

void main() {
  late Directory repo;
  late Directory logDir;

  setUp(() async {
    repo = await Directory.systemTemp.createTemp('cf_turn_files_repo_');
    logDir = await Directory.systemTemp.createTemp('cf_turn_files_log_');
    git(repo.path, ['init', '-q']);
    git(repo.path, ['config', 'user.email', 't@example.com']);
    git(repo.path, ['config', 'user.name', 'T']);
    for (final f in ['tracked.txt', 'old.txt', 'edited.txt']) {
      File('${repo.path}/$f').writeAsStringSync('one\n');
    }
    git(repo.path, ['add', '.']);
    git(repo.path, ['commit', '-q', '-m', 'init']);
    // Dirty before the turn starts, so they must not count as the turn's work.
    File('${repo.path}/old.txt').writeAsStringSync('dirty before\n');
    File('${repo.path}/edited.txt').writeAsStringSync('dirty before\n');
    File('${repo.path}/untracked_before.txt').writeAsStringSync('x\n');
  });

  tearDown(() async {
    await repo.delete(recursive: true);
    await logDir.delete(recursive: true);
  });

  /// Runs one turn in the repo and returns the files the Host reported.
  Future<Set<String>?> runTurn(_EditingAdapter adapter) async {
    final db = CodeFusionDatabase(NativeDatabase.memory());
    final host = CodeFusionHostService(
      db: db,
      providerRegistry: ProviderRegistry()..register(adapter),
      hostLogPath: '${logDir.path}/host.log',
    );
    await host.start();
    final client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    await client.connect();
    final done = Completer<Set<String>?>();
    final sub = client.events.listen((e) {
      if (e.method == HostMethods.eventAgentDelta &&
          e.payload['done'] == true &&
          !done.isCompleted) {
        final raw = e.payload['turnChangedFiles'];
        done.complete(
          raw is List
              ? {for (final f in raw) (f as Map)['path'] as String}
              : null,
        );
      }
    });
    try {
      final project = await client.addProject(repo.path);
      final conv = (await client.listConversations(project.id)).first;
      await client.sendMessage(
        conv.id,
        'go',
        executeProvider: true,
        provider: ProviderKind.claudeCode,
        workingDirectory: repo.path,
      );
      return await done.future.timeout(const Duration(seconds: 15));
    } finally {
      await sub.cancel();
      await client.dispose();
      await host.stop();
      await db.close();
    }
  }

  void edits(String dir) {
    File('$dir/tracked.txt').writeAsStringSync('two\n');
    File('$dir/edited.txt').writeAsStringSync('changed again, longer\n');
    File('$dir/new.txt').writeAsStringSync('new\n');
  }

  test('a finished turn reports only the files it touched', () async {
    final files = await runTurn(_EditingAdapter(edits));
    expect(files, {'tracked.txt', 'edited.txt', 'new.txt'});
  });

  test('a turn that fails still reports the files it changed', () async {
    final files = await runTurn(_EditingAdapter(edits, fail: true));
    expect(files, {'tracked.txt', 'edited.txt', 'new.txt'});
  });

  test('the last turn\'s files are still there after a Host restart', () async {
    final stateFile = File('${logDir.path}/turn_files.json');
    final dbFile = File('${logDir.path}/cf.db');

    Future<T> withHost<T>(
      Future<T> Function(HostClient client, CodeFusionDatabase db) body,
    ) async {
      final db = CodeFusionDatabase(NativeDatabase(dbFile));
      final host = CodeFusionHostService(
        db: db,
        providerRegistry: ProviderRegistry()..register(_EditingAdapter(edits)),
        hostLogPath: '${logDir.path}/host.log',
        turnFilesFile: stateFile,
      );
      await host.start();
      final client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
      await client.connect();
      try {
        return await body(client, db);
      } finally {
        await client.dispose();
        await host.stop();
        await db.close();
      }
    }

    final convId = await withHost((client, db) async {
      final project = await client.addProject(repo.path);
      final conv = (await client.listConversations(project.id)).first;
      await client.sendMessage(
        conv.id,
        'go',
        executeProvider: true,
        provider: ProviderKind.claudeCode,
        workingDirectory: repo.path,
      );
      // The turn ends when its files are kept.
      final end = DateTime.now().add(const Duration(seconds: 15));
      while ((await client.conversationHistory(conv.id)).turnFiles == null) {
        if (DateTime.now().isAfter(end)) fail('turn never finished');
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      return conv.id;
    });

    await withHost((client, _) async {
      final history = await client.conversationHistory(convId);
      expect(
        {for (final f in history.turnFiles!) f.path},
        {'tracked.txt', 'edited.txt', 'new.txt'},
      );
    });
  });

  group('in the transcript', () {
    late CodeFusionDatabase db;
    late CodeFusionHostService host;
    late HostClient client;
    late String convId;
    void Function(String dir) work = (_) {};
    var fails = false;

    Future<void> open({File? kept}) async {
      db = CodeFusionDatabase(NativeDatabase(File('${logDir.path}/t.db')));
      host = CodeFusionHostService(
        db: db,
        providerRegistry: ProviderRegistry()
          ..register(_EditingAdapter((d) => work(d), fail: fails)),
        hostLogPath: '${logDir.path}/host.log',
        turnFilesFile: kept,
      );
      await host.start();
      client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
      await client.connect();
      final project = await client.addProject(repo.path);
      convId = (await client.listConversations(project.id)).first.id;
    }

    Future<void> close() async {
      await client.dispose();
      await host.stop();
      await db.close();
    }

    Future<void> turn(String text, void Function(String dir) edit) async {
      work = edit;
      final done = client.events.firstWhere(
        (e) =>
            e.method == HostMethods.eventAgentDelta &&
            e.payload['done'] == true,
      );
      await client.sendMessage(
        convId,
        text,
        executeProvider: true,
        provider: ProviderKind.claudeCode,
        workingDirectory: repo.path,
      );
      await done.timeout(const Duration(seconds: 15));
    }

    /// Each user message, with the files listed under it.
    Future<List<(String, Set<String>)>> lists() async {
      final out = <(String, Set<String>)>[];
      for (final m in await client.listConversationMessages(convId)) {
        if (m.role == 'user') out.add((m.text, {}));
        if (m.role != 'files') continue;
        for (final f in jsonDecode(m.toolDetails!) as List) {
          out.last.$2.add((f as Map)['path'] as String);
        }
      }
      return out;
    }

    tearDown(() => fails = false);

    test('every turn keeps its own list, after a restart too', () async {
      await open();
      await turn('first', edits);
      await turn('a question', (_) {});
      await turn(
        'second',
        (d) => File('$d/tracked.txt').writeAsStringSync('three three\n'),
      );
      const expected = [
        ('first', {'tracked.txt', 'edited.txt', 'new.txt'}),
        ('a question', <String>{}),
        ('second', {'tracked.txt'}),
      ];
      void check(List<(String, Set<String>)> got) {
        expect([for (final g in got) g.$1], [for (final e in expected) e.$1]);
        expect([for (final g in got) g.$2], [for (final e in expected) e.$2]);
      }

      check(await lists());
      await close();
      await open();
      check(await lists());
      await close();
    });

    test('a failed turn keeps its list', () async {
      fails = true;
      await open();
      await turn('go', edits);
      expect((await lists()).single.$2, hasLength(3));
      await close();
    });

    test('a list saved before this is moved into its chat, once', () async {
      await open();
      await turn('old', (_) {});
      await close();
      final kept = File('${logDir.path}/kept.json')
        ..writeAsStringSync(
          jsonEncode({
            convId: [
              {'path': 'a.dart', 'status': 'M', 'additions': 1, 'deletions': 0},
            ],
            'gone': [
              {'path': 'b.dart', 'status': 'M', 'additions': 1, 'deletions': 0},
            ],
          }),
        );
      for (var i = 0; i < 2; i++) {
        await open(kept: kept);
        final rows = [
          for (final m in await client.listConversationMessages(convId))
            if (m.role == 'files') m.text,
        ];
        expect(rows, ['Changed 1 file']);
        await close();
      }
    });
  });

  test('a turn that changes nothing reports an empty list', () async {
    final files = await runTurn(_EditingAdapter((_) {}));
    expect(files, isEmpty);
  });
}
