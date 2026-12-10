import 'package:codefusion/services/update_checker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  UpdateChecker checker(
    String installed,
    Map<String, Object?>? latest, {
    List<Uri>? opened,
  }) => UpdateChecker(
    currentVersion: () async => installed,
    fetchLatest: () async => latest,
    openPage: (page) async => opened?.add(page),
  );

  test('compares versions part by part, not as text', () {
    expect(UpdateChecker.isNewer('1.10.0', '1.9.2'), isTrue);
    expect(UpdateChecker.isNewer('1.0.1', '1.0.0'), isTrue);
    expect(UpdateChecker.isNewer('1.0.0', '1.0.0'), isFalse);
    expect(UpdateChecker.isNewer('1.0', '1.0.0'), isFalse);
    expect(UpdateChecker.isNewer('0.9.9', '1.0.0'), isFalse);
    expect(UpdateChecker.isNewer('1.2.0+5', '1.2.0'), isFalse);
  });

  test('a newer published release is offered with its page', () async {
    final opened = <Uri>[];
    final c = checker('1.0.0', {
      'tag_name': 'v1.1.0',
      'html_url':
          'https://github.com/kevindmoore/codefusion/releases/tag/v1.1.0',
    }, opened: opened);
    await c.check();
    expect(c.state.value, UpdateCheckState.available);
    expect(c.available.value?.version, '1.1.0');
    expect(c.installed.value, '1.0.0');
    await c.openDownload();
    expect(opened.single.path, '/kevindmoore/codefusion/releases/tag/v1.1.0');
  });

  test('the same or an older release means up to date', () async {
    final c = checker('1.1.0', {'tag_name': 'v1.1.0'});
    await c.check();
    expect(c.state.value, UpdateCheckState.upToDate);
    expect(c.available.value, isNull);
  });

  test('no published release yet, or no network, is a failed check', () async {
    final none = checker('1.0.0', null);
    await none.check();
    expect(none.state.value, UpdateCheckState.failed);

    final offline = UpdateChecker(
      currentVersion: () async => '1.0.0',
      fetchLatest: () async => throw Exception('offline'),
    );
    await offline.check();
    expect(offline.state.value, UpdateCheckState.failed);
    expect(offline.available.value, isNull);
  });
}
