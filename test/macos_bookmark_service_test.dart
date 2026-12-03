import 'dart:convert';

import 'package:codefusion/services/macos_bookmark_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('codefusion/macos_bookmarks');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('saveBookmarkForPath persists bookmark and ensures access', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'createBookmark') {
            return 'encoded-bookmark-1';
          }
          return null;
        });

    final service = MacosBookmarkService(
      channel: channel,
      isMacOsOverride: true,
    );

    final saved = await service.saveBookmarkForPath(
      '/Users/kevin/Projects/app',
    );
    expect(saved, isTrue);
    expect(calls.map((c) => c.method), ['createBookmark']);

    final prefs = await SharedPreferences.getInstance();
    final stored = jsonDecode(
      prefs.getString('macos_security_bookmarks_v1')!,
    ) as Map<String, dynamic>;
    expect(stored['/Users/kevin/Projects/app'], 'encoded-bookmark-1');

    // Already active in memory, so ensureAccess does not invoke the channel.
    final hasAccess = await service.ensureAccess(
      '/Users/kevin/Projects/app/lib/main.dart',
    );
    expect(hasAccess, isTrue);
    expect(calls, hasLength(1));
  });

  test(
    'restoreAllBookmarks starts access and refreshes stale bookmarks',
    () async {
      SharedPreferences.setMockInitialValues({
        'macos_security_bookmarks_v1': jsonEncode({
          '/Users/kevin/Projects/news': 'old-bookmark',
        }),
      });

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'startAccessingBookmark') {
              return {
                'path': '/Users/kevin/Projects/news',
                'started': true,
                'stale': true,
                'bookmark': 'refreshed-bookmark',
              };
            }
            return null;
          });

      final service = MacosBookmarkService(
        channel: channel,
        isMacOsOverride: true,
      );

      await service.restoreAllBookmarks();

      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(
        prefs.getString('macos_security_bookmarks_v1')!,
      ) as Map<String, dynamic>;
      expect(stored['/Users/kevin/Projects/news'], 'refreshed-bookmark');
      expect(
        await service.ensureAccess('/Users/kevin/Projects/news/pubspec.yaml'),
        isTrue,
      );
    },
  );

  test('removeBookmark stops access and deletes persisted entry', () async {
    SharedPreferences.setMockInitialValues({
      'macos_security_bookmarks_v1': jsonEncode({
        '/Users/kevin/Projects/news': 'bookmark-1',
      }),
    });

    final stoppedPaths = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'stopAccessingPath') {
            final args = call.arguments as Map<Object?, Object?>;
            stoppedPaths.add(args['path']! as String);
          }
          return null;
        });

    final service = MacosBookmarkService(
      channel: channel,
      isMacOsOverride: true,
    );

    await service.removeBookmark('/Users/kevin/Projects/news');
    expect(stoppedPaths, ['/Users/kevin/Projects/news']);

    final prefs = await SharedPreferences.getInstance();
    final stored = jsonDecode(
      prefs.getString('macos_security_bookmarks_v1')!,
    ) as Map<String, dynamic>;
    expect(stored, isEmpty);
  });
}
