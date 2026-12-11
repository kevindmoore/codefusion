import 'package:codefusion/features/git/branch_dialog.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

/// Answers the branch requests from a pretend repository.
class _BranchHost extends FakeHostClient {
  final calls = <(String, Map<String, Object?>)>[];
  String? refuseWith;

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    calls.add((method, payload));
    switch (method) {
      case HostMethods.gitBranches:
        return {
          'branches': [
            const GitBranchInfo(
              name: 'main',
              isCurrent: true,
              worktreePath: '/repo',
              lastCommit: '1 hour ago',
            ).toJson(),
            const GitBranchInfo(name: 'feat/login').toJson(),
            const GitBranchInfo(
              name: 'side',
              worktreePath: '/repo_wt',
            ).toJson(),
          ],
        };
      case HostMethods.gitSwitchBranch || HostMethods.gitCreateBranch:
        if (refuseWith != null) throw StateError(refuseWith!);
        return {'switched': true};
    }
    return super.request(method, payload);
  }
}

void main() {
  const worktree = GitWorktreeInfo(
    path: '/repo',
    headSha: 'abc',
    branch: 'main',
    isMain: true,
  );

  Future<(bool?, _BranchHost)> open(
    WidgetTester tester, {
    String? refuseWith,
    required Future<void> Function() act,
  }) async {
    final host = _BranchHost()..refuseWith = refuseWith;
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await BranchDialog.show(
              context,
              client: host,
              worktree: worktree,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await act();
    await tester.pumpAndSettle();
    return (result, host);
  }

  testWidgets('switches to a branch picked from the list', (tester) async {
    final (result, host) = await open(
      tester,
      act: () => tester.tap(find.byKey(const Key('branch-feat/login'))),
    );
    expect(result, isTrue);
    expect(host.calls.last.$1, HostMethods.gitSwitchBranch);
    expect(host.calls.last.$2, {
      'executionDir': '/repo',
      'branchName': 'feat/login',
    });
  });

  testWidgets('the current branch and one open elsewhere cannot be picked', (
    tester,
  ) async {
    await open(tester, act: () async {});
    final main = tester.widget<ListTile>(find.byKey(const Key('branch-main')));
    final side = tester.widget<ListTile>(find.byKey(const Key('branch-side')));
    expect(main.enabled, isFalse);
    expect(side.enabled, isFalse);
    expect(find.textContaining('open in /repo_wt'), findsOneWidget);
  });

  testWidgets('typing a new name creates the branch', (tester) async {
    final (result, host) = await open(
      tester,
      act: () async {
        await tester.enterText(
          find.byKey(const Key('branch-name')),
          'feat/new',
        );
        await tester.pump();
        expect(find.text('No match.'), findsOneWidget);
        await tester.tap(find.byKey(const Key('branch-create')));
      },
    );
    expect(result, isTrue);
    expect(host.calls.last.$1, HostMethods.gitCreateBranch);
    expect(host.calls.last.$2, {
      'executionDir': '/repo',
      'branchName': 'feat/new',
    });
  });

  testWidgets('an invalid name cannot be created', (tester) async {
    await open(
      tester,
      act: () =>
          tester.enterText(find.byKey(const Key('branch-name')), 'bad name'),
    );
    expect(find.text('Not a valid branch name'), findsOneWidget);
    final button = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Not a valid branch name'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets("git's refusal is shown and the dialog stays open", (
    tester,
  ) async {
    final (result, _) = await open(
      tester,
      refuseWith:
          'Bad state: Could not switch to feat/login: error: Your local '
          'changes would be overwritten by checkout',
      act: () => tester.tap(find.byKey(const Key('branch-feat/login'))),
    );
    expect(result, isNull);
    expect(
      tester.widget<Text>(find.byKey(const Key('branch-error'))).data,
      startsWith('Could not switch to feat/login: error: Your local changes'),
    );
  });
}
