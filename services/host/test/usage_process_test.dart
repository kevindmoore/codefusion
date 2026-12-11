import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/usage/claude_limits_store.dart';
import 'package:codefusion_host/src/usage/provider_usage_service.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

import 'support/fake_tool.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('cf-usage-proc-'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('limits recorded at the same time are all kept', () async {
    final file = File('${dir.path}/limits.json');
    // Two stores on one file, as two handlers per request would have.
    await Future.wait([
      ClaudeLimitsStore(file: file).record(
        const UsageSnapshot(fiveHour: UsageWindow(utilization: 0.2)).toJson(),
      ),
      ClaudeLimitsStore(file: file).record(
        const UsageSnapshot(sevenDay: UsageWindow(utilization: 0.5)).toJson(),
      ),
    ]);
    final saved = (await ClaudeLimitsStore(file: file).read()).snapshot!;
    expect(saved.fiveHour?.utilization, 0.2);
    expect(saved.sevenDay?.utilization, 0.5);
  });

  test('a slow `agy usage` is killed when it times out', () async {
    // A program under the wrapper script, like node under npm's agy.cmd:
    // ending only the wrapper would leave it running to write the marker.
    final marker = File('${dir.path}/still-running');
    File('${dir.path}/slow.dart').writeAsStringSync('''
import 'dart:io';
void main() async {
  await Future<void>.delayed(const Duration(seconds: 2));
  File(r'${marker.path}').writeAsStringSync('');
}
''');
    final agy = FakeTool.dart(dir, 'agy', '${dir.path}/slow.dart');
    final service = ProviderUsageService(
      claudeLimits: ClaudeLimitsStore(file: File('${dir.path}/c.json')),
      agyPath: agy,
      timeout: const Duration(milliseconds: 1500),
    );
    await expectLater(service.antigravity(), throwsA(isA<TimeoutException>()));
    await Future<void>.delayed(const Duration(seconds: 3));
    expect(marker.existsSync(), isFalse);
  });
}
