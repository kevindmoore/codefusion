import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  test('takes the name from a path of any platform', () {
    expect(FileNames.of('/Users/me/a.dart'), 'a.dart');
    expect(FileNames.of(r'C:\proj\lib\a.dart'), 'a.dart');
    expect(FileNames.of('C:/proj/lib/a.dart'), 'a.dart');
    expect(FileNames.of('lib/a.dart'), 'a.dart');
    expect(FileNames.of('a.dart'), 'a.dart');
  });

  test('a folder path with a trailing separator has no name', () {
    expect(FileNames.of('lib/'), '');
    expect(FileNames.of(r'C:\proj\'), '');
  });
}
