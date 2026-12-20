import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_host/src/turn_attribution.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// Each prompt names a file to edit through an Edit tool call. A prompt
/// starting with `wait:` holds its turn open until [release] is called, so
/// another chat's turn can run inside it.
class _ChatAdapter implements AiProviderAdapter {
  final _gate = Completer<void>();
  final started = <String>{};

  void release() => _gate.complete();

  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
    kind: ProviderKind.claudeCode,
    displayName: 'Chats',
  );

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) async* {
    final wait = request.prompt.startsWith('wait:');
    var file = request.prompt.replaceFirst('wait:', '');
    // `shell:` edits the file through a shell command, which names no file.
    final shell = file.startsWith('shell:');
    file = file.replaceFirst('shell:', '');
    final path = '${request.workingDirectory}/$file';
    File(path).writeAsStringSync('edited by ${request.conversationId}\n');
    yield AgentEvent(
      conversationId: request.conversationId,
      kind: AgentEventKind.toolCall,
      toolName: shell ? 'Bash' : 'Edit',
      toolInput: shell
          ? jsonEncode({'command': "python3 - <<'EOF'\n...\nEOF"})
          : jsonEncode({
              'file_path': path,
              'old_string': 'a',
              'new_string': 'b',
            }),
    );
    started.add(file);
    if (wait) await _gate.future;
    yield AgentEvent(
      conversationId: request.conversationId,
      kind: AgentEventKind.completed,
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
  late CodeFusionDatabase db;
  late CodeFusionHostService host;
  late HostClient client;
  late _ChatAdapter adapter;
  final done = <String, Set<String>>{};
  late StreamSubscription<HostEnvelope> sub;

  setUp(() async {
    repo = await Directory.systemTemp.createTemp('cf_overlap_repo_');
    logDir = await Directory.systemTemp.createTemp('cf_overlap_log_');
    git(repo.path, ['init', '-q']);
    git(repo.path, ['config', 'user.email', 't@example.com']);
    git(repo.path, ['config', 'user.name', 'T']);
    for (final f in ['a.txt', 'b.txt']) {
      File('${repo.path}/$f').writeAsStringSync('one\n');
    }
    git(repo.path, ['add', '.']);
    git(repo.path, ['commit', '-q', '-m', 'init']);

    adapter = _ChatAdapter();
    db = CodeFusionDatabase(NativeDatabase.memory());
    host = CodeFusionHostService(
      db: db,
      providerRegistry: ProviderRegistry()..register(adapter),
      hostLogPath: '${logDir.path}/host.log',
    );
    await host.start();
    client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    await client.connect();
    done.clear();
    sub = client.events.listen((e) {
      if (e.method == HostMethods.eventAgentDelta &&
          e.payload['done'] == true &&
          e.payload['turnChangedFiles'] is List) {
        done[e.payload['conversationId'] as String] = {
          for (final f in e.payload['turnChangedFiles'] as List)
            (f as Map)['path'] as String,
        };
      }
    });
  });

  tearDown(() async {
    await sub.cancel();
    await client.dispose();
    await host.stop();
    await db.close();
    await repo.delete(recursive: true);
    await logDir.delete(recursive: true);
  });

  Future<void> until(bool Function() test, String what) async {
    final end = DateTime.now().add(const Duration(seconds: 15));
    while (!test()) {
      if (DateTime.now().isAfter(end)) fail('timed out waiting for $what');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<void> send(String convId, String prompt) => client.sendMessage(
    convId,
    prompt,
    executeProvider: true,
    provider: ProviderKind.claudeCode,
    workingDirectory: repo.path,
  );

  test('two chats working at once each get only their own files', () async {
    final project = await client.addProject(repo.path);
    final first = (await client.listConversations(project.id)).first;
    final second = await client.createConversation(
      projectId: project.id,
      title: 'Second',
    );

    // The first chat's long turn is still running when the second one
    // edits a different file and finishes.
    await send(first.id, 'wait:a.txt');
    await until(() => adapter.started.contains('a.txt'), 'first turn');
    await send(second.id, 'b.txt');
    await until(() => done.containsKey(second.id), 'second turn');
    adapter.release();
    await until(() => done.containsKey(first.id), 'first turn end');

    expect(done[first.id], {'a.txt'});
    expect(done[second.id], {'b.txt'});
  });

  test('a file changed by a shell command is kept when another chat ran '
      'alongside', () async {
    final project = await client.addProject(repo.path);
    final first = (await client.listConversations(project.id)).first;
    final second = await client.createConversation(
      projectId: project.id,
      title: 'Second',
    );

    // The long turn changes a.txt with a shell command, which names no
    // file; the other chat edits b.txt meanwhile.
    await send(first.id, 'wait:shell:a.txt');
    await until(() => adapter.started.contains('a.txt'), 'first turn');
    await send(second.id, 'b.txt');
    await until(() => done.containsKey(second.id), 'second turn');
    adapter.release();
    await until(() => done.containsKey(first.id), 'first turn end');

    // a.txt is unclaimed, so it is the first chat's; b.txt stays the
    // second's.
    expect(done[first.id], {'a.txt'});
    expect(done[second.id], {'b.txt'});
  });

  group('editedPaths', () {
    test('takes the file an edit names, relative to the folder', () {
      expect(editedPaths('Edit', '{"file_path":"/p/lib/a.dart"}', '/p'), {
        'lib/a.dart',
      });
      expect(editedPaths('Write', '{"file_path":"/p/new.txt"}', '/p'), {
        'new.txt',
      });
    });

    test('takes a Windows path in any case, with / like git', () {
      final input = jsonEncode({'file_path': r'c:\Repo\lib\a.dart'});
      expect(editedPaths('Edit', input, r'C:\repo'), {'lib/a.dart'});
    }, testOn: 'windows');

    test('ignores reads and searches', () {
      expect(editedPaths('Read', '{"file_path":"/p/a.dart"}', '/p'), isEmpty);
      expect(editedPaths('Grep', '{"path":"/p"}', '/p'), isEmpty);
    });

    test('reads every file out of a patch', () {
      const patch =
          '*** Begin Patch\n*** Update File: lib/a.dart\n@@\n-x\n+y\n'
          '*** Add File: lib/b.dart\n+z\n*** End Patch';
      expect(editedPaths('apply_patch', patch, '/p'), {
        'lib/a.dart',
        'lib/b.dart',
      });
    });
  });
}
