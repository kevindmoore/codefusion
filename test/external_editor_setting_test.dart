import 'package:codefusion/features/settings/external_editor.dart';
import 'package:codefusion/features/settings/external_editor_setting.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Project project([String? editor]) => Project(
    id: 'p1',
    name: 'App',
    rootPath: '/tmp/app',
    preferredExternalEditor: editor,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  final chosen = <String>[];
  setUp(chosen.clear);
  final realPicker = ExternalEditor.pickApplication;
  tearDown(() => ExternalEditor.pickApplication = realPicker);

  Future<void> pump(WidgetTester tester, Project? p) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ExternalEditorSetting(project: p, onChanged: chosen.add),
      ),
    ),
  );

  testWidgets('offers editors only; Finder is gone', (tester) async {
    await pump(tester, project());
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.text('IntelliJ IDEA'), findsWidgets);
    expect(find.text('VS Code'), findsOneWidget);
    expect(find.text('Finder'), findsNothing);

    await tester.tap(find.text('VS Code'));
    await tester.pumpAndSettle();
    expect(chosen, ['vscode']);
  });

  testWidgets('any application can be picked and is shown by name', (
    tester,
  ) async {
    ExternalEditor.pickApplication = () async => '/Applications/Zed.app';
    await pump(tester, project());
    await tester.tap(find.text('Choose Application...'));
    await tester.pumpAndSettle();
    expect(chosen, ['app:/Applications/Zed.app']);

    await pump(tester, project('app:/Applications/Zed.app'));
    expect(find.text('Zed'), findsOneWidget);
  });

  testWidgets('an old Finder choice falls back to IntelliJ IDEA', (
    tester,
  ) async {
    await pump(tester, project('finder'));
    expect(find.text('IntelliJ IDEA'), findsOneWidget);
    expect(ExternalEditor.toolIdFor(project('finder')), 'idea');
  });

  testWidgets('without a project it says to pick one', (tester) async {
    await pump(tester, null);
    expect(find.textContaining('Select a project'), findsOneWidget);
  });
}
