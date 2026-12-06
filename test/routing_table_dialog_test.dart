import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/settings/routing_table_dialog.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _models = {for (final p in ProviderKind.values) p: p.fallbackModels};

Future<void> _open(
  WidgetTester tester,
  Map<String, List<String>> saved, {
  bool allowFable = false,
  void Function(Map<String, List<String>>?)? onResult,
}) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            final r = await showRoutingTableDialog(
              context,
              saved,
              allowFable: allowFable,
              modelsByProvider: _models,
            );
            onResult?.call(r);
          },
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('cells show provider models, including other providers', (
    tester,
  ) async {
    await _open(tester, {
      'question': [
        'codex/gpt-6.2-sol:low',
        'sonnet:medium',
        'opus:high',
        'opus:high',
      ],
    });
    expect(find.text('Auto routing table'), findsOneWidget);
    expect(find.text('Codex · GPT-6.2-Sol'), findsOneWidget);
    // Haiku is now only in mechanical tier 1.
    expect(find.text('Claude Haiku 5.5'), findsOneWidget);
    expect(find.text('Opus while Fable off'), findsNWidgets(2));
  });

  testWidgets('picking an Antigravity model limits effort and returns it', (
    tester,
  ) async {
    Map<String, List<String>>? result;
    await _open(tester, const {}, onResult: (r) => result = r);

    // Mechanical tier 1 defaults to Claude Haiku; move it to Antigravity.
    await tester.tap(find.text('Claude Haiku 5.5').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Antigravity · Gemini 4 Neon').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    final cell = RoutingCells.parse(result!['mechanical']!.first)!;
    expect(
      (cell.provider, cell.model, cell.effort),
      (ProviderKind.antigravity, 'gemini-4-neon', 'medium'),
    );
  });

  testWidgets('Reset restores the defaults', (tester) async {
    Map<String, List<String>>? result;
    await _open(
      tester,
      {
        'build': [
          'codex/gpt-6.2-sol:low',
          'haiku:low',
          'haiku:low',
          'haiku:low',
        ],
      },
      allowFable: true,
      onResult: (r) => result = r,
    );
    expect(find.text('Opus while Fable off'), findsNothing);
    await tester.tap(find.text('Reset to defaults'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(result, RoutingCells.defaults);
  });
}
