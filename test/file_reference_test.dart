import 'package:codefusion/features/conversation/file_reference.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('file paths keep their full text and lose only the line suffix', () {
    final withLine = FileReference.tryParse('lib/app/main.dart:42');
    expect(withLine?.path, 'lib/app/main.dart');
    expect(withLine?.line, 42);

    final withColumn = FileReference.tryParse('/abs/path/x.ts:7:3');
    expect(withColumn?.path, '/abs/path/x.ts');
    expect(withColumn?.line, 7);

    expect(FileReference.tryParse('pubspec.yaml')?.path, 'pubspec.yaml');
    expect(FileReference.tryParse('.gitignore')?.path, '.gitignore');
    expect(
      FileReference.tryParse('docs/notes.weird')?.path,
      'docs/notes.weird',
    );
  });

  test('code that is not a file gets no reference', () {
    for (final text in [
      'flutter test',
      'widget.text',
      'Clipboard.setData',
      'https://example.com/a.dart',
      'lib/features/',
      'v1.2',
      '',
    ]) {
      expect(FileReference.tryParse(text), isNull, reason: text);
    }
  });
}
