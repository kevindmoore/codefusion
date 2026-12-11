import 'dart:io';

import 'package:codefusion/services/local_host_token.dart';
import 'package:core/io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late PlatformEnv platform;
  final local = Uri.parse('ws://127.0.0.1:7420');

  setUp(() {
    // Desktop, whatever flutter_test's default target platform is.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    dir = Directory.systemTemp.createTempSync('cf_token_');
    platform = PlatformEnv(environment: {'CODEFUSION_DATA_DIR': dir.path});
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    dir.deleteSync(recursive: true);
  });

  test('reads the token a local Host wrote', () {
    File('${dir.path}/host_token').writeAsStringSync('abc123\n');
    expect(LocalHostToken.read(local, platform: platform), 'abc123');
  });

  test('nothing when the file is missing or blank', () {
    expect(LocalHostToken.read(local, platform: platform), isNull);
    File('${dir.path}/host_token').writeAsStringSync('  \n');
    expect(LocalHostToken.read(local, platform: platform), isNull);
  });

  test('never for a Host on another computer', () {
    File('${dir.path}/host_token').writeAsStringSync('abc123');
    final remote = Uri.parse('wss://host.example.com');
    expect(LocalHostToken.read(remote, platform: platform), isNull);
  });

  test('never on a phone', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    File('${dir.path}/host_token').writeAsStringSync('abc123');
    expect(LocalHostToken.read(local, platform: platform), isNull);
  });
}
