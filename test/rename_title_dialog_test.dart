import 'package:codefusion/features/projects/rename_title_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // The desktop and phones place the cursor differently when a field gets
  // focus, so check both.
  testWidgets(
    'the old name is selected when the dialog opens',
    (tester) async {
      final saved = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<String>(
                context: context,
                builder: (_) => RenameTitleDialog(
                  dialogTitle: 'Rename Project',
                  initialTitle: 'My Project',
                  onSave: saved.add,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final field = tester.state<EditableTextState>(find.byType(EditableText));
      expect(field.widget.focusNode.hasFocus, isTrue);
      final value = field.textEditingValue;
      expect(value.selection.textInside(value.text), 'My Project');

      await tester.enterText(find.byType(EditableText), 'New Name');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved, ['New Name']);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
