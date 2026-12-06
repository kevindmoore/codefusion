import 'package:codefusion/features/settings/local_model_section.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _local = 'lmstudio/google/gemma-4-31b-qat';

void main() {
  testWidgets('finds local models, picks one and toggles cells', (
    tester,
  ) async {
    var model = '';
    var cells = RouterEndpointConfig.defaultLocalCells;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) => LocalModelSection(
                localModel: model,
                localCells: cells,
                findModels: () async => (models: [_local], error: null),
                onChanged: (m, c) => setState(() {
                  model = m;
                  cells = c;
                }),
              ),
            ),
          ),
        ),
      ),
    );
    // Off: no cell chips yet.
    expect(find.byType(FilterChip), findsNothing);

    await tester.tap(find.text('Find local models'));
    await tester.pumpAndSettle();
    expect(find.text('1 local models found'), findsOneWidget);

    await tester.tap(find.text('Off'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_local).last);
    await tester.pumpAndSettle();
    expect(model, _local);
    expect(find.byType(FilterChip), findsNWidgets(20));

    // build, tier 1 is the 9th chip (question 1-4, mechanical 1-4, build 1).
    await tester.tap(find.byType(FilterChip).at(8));
    await tester.pumpAndSettle();
    expect(cells, contains('build:1'));
    await tester.tap(find.byType(FilterChip).at(0));
    await tester.pumpAndSettle();
    expect(cells, isNot(contains('question:1')));
  });

  testWidgets('shows why no local model was found', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LocalModelSection(
            localModel: '',
            localCells: const [],
            findModels: () async =>
                (models: const <String>[], error: 'server not reachable'),
            onChanged: (_, _) {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Find local models'));
    await tester.pumpAndSettle();
    expect(find.text('server not reachable'), findsOneWidget);
  });
}
