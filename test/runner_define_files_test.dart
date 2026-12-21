import 'package:codefusion/features/runners/declarative_module_form.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const module = DevelopmentModuleDefinition(
    id: 'flutter',
    name: 'Flutter',
    description: '',
    fields: [
      ModuleFieldSchema(
        key: 'entryPoint',
        label: 'Entry Point',
        type: ModuleFieldType.filePath,
        defaultValue: 'lib/main.dart',
      ),
      ModuleFieldSchema(
        key: 'dartDefineFiles',
        label: 'Dart Define Files',
        type: ModuleFieldType.filePath,
      ),
    ],
  );

  testWidgets('Browse adds define files, relative inside the project', (
    tester,
  ) async {
    Map<String, String>? saved;
    final picks = [
      ['/src/app/env/dev.json'],
      ['/src/app/env/my keys.env', '/elsewhere/shared.json'],
      ['/src/app/lib/main_dev.dart'],
    ];
    final multiples = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeclarativeModuleForm(
            module: module,
            projectRoot: '/src/app',
            pickFiles: ({required multiple}) async {
              multiples.add(multiple);
              return picks.removeAt(0);
            },
            onSave: (_, values) => saved = {...values},
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Add Files'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add Files'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Browse'));
    await tester.pumpAndSettle();

    const files = 'env/dev.json "env/my keys.env" /elsewhere/shared.json';
    expect(find.text(files), findsOneWidget);
    expect(find.text('lib/main_dev.dart'), findsOneWidget);
    expect(multiples, [true, true, false]);

    await tester.tap(find.text('Save Runner'));
    expect(saved?['dartDefineFiles'], files);
    expect(saved?['entryPoint'], 'lib/main_dev.dart');
  });
}
