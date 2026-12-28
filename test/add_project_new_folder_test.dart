import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/add_project_dialog.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

void main() {
  testWidgets('Browse lets the user make a new folder', (tester) async {
    final platform = _FakeFileSelector();
    final before = FileSelectorPlatform.instance;
    FileSelectorPlatform.instance = platform;
    addTearDown(() => FileSelectorPlatform.instance = before);
    final store = WorkspaceStore(FakeHostClient());

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showAddProjectDialog(context, store),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Browse...'));
    await tester.pumpAndSettle();

    expect(platform.options?.canCreateDirectories, isTrue);
    expect(find.text('/tmp/brand_new'), findsOneWidget);
    expect(find.text('brand_new'), findsOneWidget);
  });
}

class _FakeFileSelector extends FileSelectorPlatform {
  FileDialogOptions? options;

  @override
  Future<String?> getDirectoryPathWithOptions(FileDialogOptions options) async {
    this.options = options;
    return '/tmp/brand_new';
  }
}
