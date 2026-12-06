@TestOn('mac-os || linux')
library;

import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/usage/claude_limits_store.dart';
import 'package:codefusion_host/src/usage/provider_usage_service.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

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
    final marker = File('${dir.path}/still-running');
    final agy = File('${dir.path}/agy')
      ..writeAsStringSync('#!/bin/sh\nsleep 1\ntouch "${marker.path}"\n');
    await Process.run('chmod', ['+x', agy.path], runInShell: false);
    final service = ProviderUsageService(
      claudeLimits: ClaudeLimitsStore(file: File('${dir.path}/c.json')),
      agyPath: agy.path,
      timeout: const Duration(milliseconds: 200),
    );
    await expectLater(service.antigravity(), throwsA(isA<TimeoutException>()));
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(marker.existsSync(), isFalse);
  });
}
