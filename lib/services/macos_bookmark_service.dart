import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists and restores macOS security-scoped bookmarks for sandboxed
/// project directories selected by the user.
class MacosBookmarkService {
  MacosBookmarkService({
    MethodChannel? channel,
    Future<SharedPreferences> Function()? prefsProvider,
    bool? isMacOsOverride,
  }) : _channel = channel ?? const MethodChannel(_channelName),
       _prefsProvider = prefsProvider ?? SharedPreferences.getInstance,
       _platformOverride = isMacOsOverride;

  static const _channelName = 'codefusion/macos_bookmarks';
  static const _prefsKey = 'macos_security_bookmarks_v1';

  final MethodChannel _channel;
  final Future<SharedPreferences> Function() _prefsProvider;
  final bool? _platformOverride;
  final Set<String> _activePaths = {};

  bool get _isSupported => _platformOverride ?? Platform.isMacOS;

  /// Creates and persists a security-scoped bookmark for [path].
  Future<bool> saveBookmarkForPath(String path) async {
    if (!_isSupported || path.isEmpty) return false;
    try {
      final bookmark = await _channel.invokeMethod<String>('createBookmark', {
        'path': path,
      });
      if (bookmark == null || bookmark.isEmpty) return false;

      final bookmarks = await _readBookmarks();
      bookmarks[path] = bookmark;
      await _writeBookmarks(bookmarks);
      _activePaths.add(path);
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Restores access for all persisted security-scoped bookmarks.
  Future<void> restoreAllBookmarks() async {
    if (!_isSupported) return;
    final bookmarks = await _readBookmarks();
    if (bookmarks.isEmpty) return;

    var updated = false;
    final nextBookmarks = Map<String, String>.from(bookmarks);

    for (final entry in bookmarks.entries) {
      final refreshed = await _startAccessing(entry.key, entry.value);
      if (refreshed != null && refreshed.isNotEmpty) {
        nextBookmarks[entry.key] = refreshed;
        updated = true;
      }
    }

    if (updated) {
      await _writeBookmarks(nextBookmarks);
    }
  }

  /// Ensures security-scoped access is active for [path] or a bookmarked
  /// ancestor directory.
  Future<bool> ensureAccess(String path) async {
    if (!_isSupported || path.isEmpty) return false;
    if (_isPathActive(path)) return true;

    final bookmarks = await _readBookmarks();
    final match = _findMatchingEntry(path, bookmarks);
    if (match == null) return false;

    final refreshed = await _startAccessing(match.key, match.value);
    if (refreshed != null && refreshed.isNotEmpty) {
      bookmarks[match.key] = refreshed;
      await _writeBookmarks(bookmarks);
    }
    return _isPathActive(path);
  }

  /// Stops accessing [path] and removes any persisted bookmark for it.
  Future<void> removeBookmark(String path) async {
    if (!_isSupported || path.isEmpty) return;
    _activePaths.remove(path);
    try {
      await _channel.invokeMethod<void>('stopAccessingPath', {'path': path});
    } on MissingPluginException {
      // Ignore in test/non-macOS environments.
    } on PlatformException {
      // Ignore stop failures during cleanup.
    }

    final bookmarks = await _readBookmarks();
    if (bookmarks.remove(path) != null) {
      await _writeBookmarks(bookmarks);
    }
  }

  bool _isPathActive(String path) {
    for (final active in _activePaths) {
      if (path == active || path.startsWith('$active/')) {
        return true;
      }
    }
    return false;
  }

  MapEntry<String, String>? _findMatchingEntry(
    String path,
    Map<String, String> bookmarks,
  ) {
    MapEntry<String, String>? best;
    for (final entry in bookmarks.entries) {
      final isMatch = path == entry.key || path.startsWith('${entry.key}/');
      if (isMatch && (best == null || entry.key.length > best.key.length)) {
        best = entry;
      }
    }
    return best;
  }

  Future<String?> _startAccessing(String path, String bookmark) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'startAccessingBookmark',
        {'bookmark': bookmark},
      );
      if (result == null) return null;
      final started = result['started'] == true;
      final resolvedPath = (result['path'] as String?) ?? path;
      if (started) {
        _activePaths.add(resolvedPath);
      }
      return result['bookmark'] as String?;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<Map<String, String>> _readBookmarks() async {
    final prefs = await _prefsProvider();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    } on FormatException {
      return {};
    }
  }

  Future<void> _writeBookmarks(Map<String, String> bookmarks) async {
    final prefs = await _prefsProvider();
    await prefs.setString(_prefsKey, jsonEncode(bookmarks));
  }
}
