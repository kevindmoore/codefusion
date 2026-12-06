import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/mobile_workspace.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:codefusion/features/projects/rename_title_dialog.dart';
import 'package:codefusion/features/settings/host_connection_dialog.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Opens every panel of the phone layout, with and without the on-screen
/// keyboard, focusing the panel's first text field the way a user would,
/// then opens the text-entry dialogs with the keyboard up. Fails listing
/// every layout overflow found, so the whole class of "yellow-and-black
/// stripe" bugs on mobile is caught rather than one screen at a time.
void main() {
  setUp(() async {
    await getIt.reset();
    configureDependencies();
  });

  // (label, logical screen size, keyboard height). The small phone is the
  // stress case: with its keyboard up a panel gets about 300px of height,
  // like a foldable's cover screen with the keyboard's suggestion strip.
  const devices = [
    ('390x844 phone', Size(390, 844), 336.0),
    ('360x740 small phone', Size(360, 740), 380.0),
  ];

  for (final (label, size, keyboard) in devices) {
    for (final keyboardUp in [false, true]) {
      testWidgets(
        '$label has no overflows (keyboard ${keyboardUp ? 'up' : 'down'})',
        (tester) => _checkLayout(
          tester,
          size: size,
          keyboardHeight: keyboardUp ? keyboard : 0,
        ),
      );
    }
  }
}

const _primaryTabs = ['Projects', 'Chat', 'Changes', 'Diff'];
const _morePanels = [
  'Files',
  'Git & Worktrees',
  'App Runner',
  'Terminal',
  'Runner Logs',
  'Diagnostics',
  'Memory',
  'Settings',
];

Future<void> _checkLayout(
  WidgetTester tester, {
  required Size size,
  required double keyboardHeight,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewInsets);

  final store = getIt<WorkspaceStore>();
  _seedStore(store);

  final overflows = <String>[];
  var where = 'startup';
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    final message = details.exceptionAsString();
    if (message.contains('overflowed')) {
      overflows.add('$where: ${message.split('\n').first}');
    } else {
      original?.call(details);
    }
  };

  // Focus the panel's first text field (if any), raise the keyboard, then
  // lower it again so the next tab is reachable.
  Future<void> withKeyboard() async {
    if (keyboardHeight == 0) {
      await tester.pumpAndSettle();
      return;
    }
    final fields = find.byType(EditableText);
    if (fields.evaluate().isNotEmpty) {
      await tester.showKeyboard(fields.first);
    }
    tester.view.viewInsets = FakeViewPadding(bottom: keyboardHeight);
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
  }

  // Opens a dialog with the keyboard up, then closes it.
  Future<void> dialog(String name, void Function(BuildContext) open) async {
    where = name;
    open(tester.element(find.byType(MobileWorkspace)));
    await tester.pumpAndSettle();
    tester.view.viewInsets = FakeViewPadding(bottom: keyboardHeight);
    await tester.pumpAndSettle();
    tester.view.resetViewInsets();
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
  }

  try {
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();

    for (final tab in _primaryTabs) {
      where = tab;
      await tester.tap(find.text(tab).last);
      await withKeyboard();
    }
    for (final panel in _morePanels) {
      where = panel;
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(panel).last);
      await withKeyboard();
    }

    if (keyboardHeight > 0) {
      await dialog('Add Project dialog', (c) => showAddProjectDialog(c, store));
      await dialog(
        'Rename dialog',
        (c) => showDialog<void>(
          context: c,
          builder: (_) => RenameTitleDialog(
            dialogTitle: 'Rename Conversation',
            initialTitle: 'Wire the reranker into retrieval',
            onSave: (_) {},
          ),
        ),
      );
      await dialog(
        'Host connection dialog',
        (c) => showHostConnectionDialog(c, store),
      );
    }
  } finally {
    FlutterError.onError = original;
  }

  expect(
    overflows,
    isEmpty,
    reason:
        'Layout overflows at ${size.width.toInt()}x${size.height.toInt()} '
        '(keyboard $keyboardHeight):\n${overflows.join('\n')}',
  );
}

void _seedStore(WorkspaceStore store) {
  final now = DateTime.now().toUtc();
  store.projects.value = [
    Project(
      id: 'p1',
      name: 'a_project_with_a_fairly_long_name',
      rootPath:
          '/Users/someone/Projects/FlutterApps/a_project_with_a_long_path',
      createdAt: now,
      updatedAt: now,
    ),
  ];
  store.conversationsByProject.value = {
    'p1': [
      Conversation(
        id: 'c1',
        projectId: 'p1',
        title: 'Wire the reranker into retrieval behind a setting',
        model: 'sonnet',
        effort: 'medium',
        createdAt: now,
        updatedAt: now,
      ),
    ],
  };
  store.selectedProjectId.value = 'p1';
  store.selectedConversationId.value = 'c1';
  store.messagesByConversation.value = {
    'c1': const [
      ChatEntry(
        id: 'm1',
        role: 'user',
        text: 'Add a focused test for score ordering in the reranker.',
      ),
      ChatEntry(
        id: 'm2',
        role: 'tool',
        text: 'Bash: dart test test/retrieval/reranker_test.dart',
      ),
      ChatEntry(
        id: 'm3',
        role: 'assistant',
        text:
            'Done. See lib/retrieval/cross_encoder.dart:42 for the scoring.\n'
            '```dart\nfinal scored = await _crossEncoder.score(query, candidates.map((c) => c.text).toList());\n```',
      ),
    ],
  };
  store.pendingPermissions.value = const [
    PendingPermission(
      requestId: 'perm-1',
      conversationId: 'c1',
      toolName: 'Bash',
      description:
          'flutter test --coverage test/some/deeply/nested/path_test.dart',
    ),
  ];
  store.changedFiles.value = const [
    GitChangedFile(
      path: 'lib/features/some/deeply/nested/folder/a_long_file_name.dart',
      status: 'M',
      additions: 120,
      deletions: 48,
    ),
    GitChangedFile(
      path: 'test/a_new_test_file.dart',
      status: '?',
      additions: 54,
      deletions: 0,
    ),
  ];
}
