import 'package:codefusion_host/src/agent_turn_reporter.dart';
import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:codefusion_host/src/permissions/permission_suggester.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

/// A client that connects while a prompt waits (a phone the OS suspended)
/// gets it from `permission.pending`, since it missed the event.
void main() {
  late CodeFusionDatabase db;
  late HostPermissionHandler permissions;
  late AgentTurnReporter reporter;

  Future<List<Object?>> pending() async =>
      (await permissions.handle(
            HostMethods.permissionPending,
            const {},
          ))['requests']
          as List<Object?>;

  setUp(() {
    db = CodeFusionDatabase(NativeDatabase.memory());
    permissions = HostPermissionHandler(
      store: PermissionStore(null),
      userSettings: () => const {},
    );
    reporter = AgentTurnReporter(
      db: db,
      emitEvent: (_, _) {},
      log: HostLog.none(),
      permissions: permissions,
    );
  });

  tearDown(() => db.close());

  test('a waiting prompt is listed until it is answered', () async {
    final answer = reporter.askUser(
      'c1',
      'r1',
      'Bash',
      '{"command":"flutter test"}',
      PermissionSuggester.suggest('Bash', {'command': 'flutter test'}),
    );
    await Future<void>.delayed(Duration.zero);
    final listed = await pending();
    expect(listed, hasLength(1));
    expect((listed.single! as Map)['requestId'], 'r1');
    expect((listed.single! as Map)['exactRule'], isNotNull);

    await permissions.handle(HostMethods.permissionRespond, {
      'requestId': 'r1',
      'approved': true,
    });
    expect((await answer).approved, isTrue);
    expect(await pending(), isEmpty);
  });

  test('a question is listed, and dropped when the Host shuts down', () async {
    final answers = reporter.askQuestions('c1', 'q1', 'AskUserQuestion', '{}');
    await Future<void>.delayed(Duration.zero);
    expect(await pending(), hasLength(1));

    permissions.broker.cancelAll();
    expect(await answers, isNull);
    expect(await pending(), isEmpty);
  });
}
