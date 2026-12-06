import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/setup_dialog.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

SetupItem _item(
  String id,
  SetupItemKind kind,
  SetupItemState state, {
  String? version,
  String? location,
  String? detail,
}) => SetupItem(
  id: id,
  name: id,
  kind: kind,
  state: state,
  version: version,
  location: location,
  detail: detail,
  docsUrl: 'https://example.com/$id',
);

Future<void> _open(WidgetTester tester, List<SetupItem> items) async {
  final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSetupDialog(
              context,
              store,
              firstRun: true,
              initialItems: items,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('groups what was found and offers the missing ones', (
    tester,
  ) async {
    await _open(tester, [
      _item(
        'Claude Code',
        SetupItemKind.provider,
        SetupItemState.ready,
        version: '2.1.335 (Claude Code)',
        location: '/Users/me/.local/bin/claude',
      ),
      _item(
        'Codex',
        SetupItemKind.provider,
        SetupItemState.missing,
        detail: '`codex` was not found.',
      ),
      _item(
        'Local model server',
        SetupItemKind.modelServer,
        SetupItemState.ready,
        detail: '2 models: a, b',
      ),
      _item('Flutter SDK', SetupItemKind.tool, SetupItemState.broken),
    ]);

    expect(find.text('Welcome to CodeFusion'), findsOneWidget);
    expect(find.text('AI coding tools'), findsOneWidget);
    expect(
      find.text('2.1.335 (Claude Code) · /Users/me/.local/bin/claude'),
      findsOneWidget,
    );
    expect(find.text('Not found'), findsOneWidget);
    expect(find.text('Broken'), findsOneWidget);
    // Ready rows have no install link; the missing and broken ones do.
    expect(find.text('Install page'), findsNWidgets(2));
    // One AI tool is ready, so there's nothing to skip.
    expect(find.text('Skip for now'), findsNothing);

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to CodeFusion'), findsNothing);
  });

  testWidgets('with no AI tool it says so and allows skipping', (tester) async {
    await _open(tester, [
      _item('Claude Code', SetupItemKind.provider, SetupItemState.missing),
      _item('Git', SetupItemKind.tool, SetupItemState.ready),
    ]);
    expect(find.textContaining('No AI coding tool was found'), findsOneWidget);
    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to CodeFusion'), findsNothing);
  });
}
