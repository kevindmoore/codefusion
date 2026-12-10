import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:signals/signals_flutter.dart';

/// A newer CodeFusion published on GitHub Releases.
typedef AvailableUpdate = ({String version, Uri page});

/// Where the update check is in its work, for the Settings row.
enum UpdateCheckState { idle, checking, upToDate, available, failed }

/// Checks GitHub Releases for a newer Mac app. Only *published* releases
/// count: GitHub's "latest release" skips drafts and pre-releases, so
/// nothing reaches users until the owner presses Publish.
///
/// It only tells the user and opens the release page; it never downloads
/// or installs anything itself.
class UpdateChecker {
  UpdateChecker({
    required this.currentVersion,
    Future<Map<String, Object?>?> Function()? fetchLatest,
    Future<void> Function(Uri page)? openPage,
  }) : _fetchLatest = fetchLatest ?? _fetchFromGitHub,
       _openPage = openPage ?? _openInBrowser;

  static const repo = 'kevindmoore/codefusion';
  static final releasesPage = Uri.parse('https://github.com/$repo/releases');

  /// The running app's version, e.g. `1.0.0` (no build number).
  final Future<String> Function() currentVersion;
  final Future<Map<String, Object?>?> Function() _fetchLatest;
  final Future<void> Function(Uri page) _openPage;

  final available = signal<AvailableUpdate?>(null);
  final state = signal(UpdateCheckState.idle);
  final installed = signal<String?>(null);

  Future<void>? _running;

  /// Asks GitHub once; a second call while one runs shares it.
  Future<void> check() => _running ??= _check().whenComplete(() {
    _running = null;
  });

  Future<void> _check() async {
    state.value = UpdateCheckState.checking;
    try {
      final current = await currentVersion();
      installed.value = current;
      final release = await _fetchLatest();
      final tag = release?['tag_name'] as String?;
      final url = release?['html_url'] as String?;
      if (tag == null) {
        state.value = UpdateCheckState.failed;
        return;
      }
      final latest = tag.startsWith('v') ? tag.substring(1) : tag;
      if (isNewer(latest, current)) {
        available.value = (
          version: latest,
          page: url == null ? releasesPage : Uri.parse(url),
        );
        state.value = UpdateCheckState.available;
      } else {
        available.value = null;
        state.value = UpdateCheckState.upToDate;
      }
    } catch (_) {
      state.value = UpdateCheckState.failed;
    }
  }

  /// Opens the release page of [available], or the releases list.
  Future<void> openDownload() =>
      _openPage(available.value?.page ?? releasesPage);

  /// Whether version [a] is newer than [b] (`1.10.0` > `1.9.2`). Anything
  /// after `-` or `+` is ignored; missing parts count as 0.
  static bool isNewer(String a, String b) {
    List<int> parts(String v) => [
      for (final p in v.split(RegExp(r'[-+]')).first.split('.'))
        int.tryParse(p) ?? 0,
    ];
    final x = parts(a);
    final y = parts(b);
    for (var i = 0; i < 3; i++) {
      final l = i < x.length ? x[i] : 0;
      final r = i < y.length ? y[i] : 0;
      if (l != r) return l > r;
    }
    return false;
  }

  static Future<Map<String, Object?>?> _fetchFromGitHub() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(
        Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
      );
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'CodeFusion-update-check');
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final body = await response.transform(utf8.decoder).join();
      // 404: no published release yet.
      if (response.statusCode != 200) return null;
      return (jsonDecode(body) as Map).cast<String, Object?>();
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> _openInBrowser(Uri page) async {
    if (!Platform.isMacOS) return;
    await Process.run('/usr/bin/open', [page.toString()]);
  }
}
