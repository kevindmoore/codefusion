import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/usage/claude_limits_store.dart';
import 'package:codefusion_host/src/usage/provider_usage_parsers.dart';
import 'package:codefusion_host/src/usage/provider_usage_service.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

// Captured from `codex app-server` 0.167.0, `account/rateLimits/read`.
const _codexResult = '''
{"ordinaryUsageAllowed":true,
 "rateLimits":{"limitId":"codex","primary":{"usedPercent":1,
   "windowDurationMins":10080,"resetsAt":1797011686},"secondary":null,
   "planType":"prolite"},
 "rateLimitsByLimitId":{"codex":{"limitId":"codex","limitName":null,
   "primary":{"usedPercent":1,"windowDurationMins":10080,
   "resetsAt":1797011686},"secondary":null,"planType":"prolite"}},
 "rateLimitResetCredits":{"availableCount":2,"credits":[]}}
''';

// Captured from `agy usage --json` (agy 1.5.25), trimmed.
const _agyUsage = '''
{"status":"SUCCESS","command":{"name":"usage","data":{
 "description":"Within each group, models share a weekly limit and a 5-hour limit.",
 "groups":[
  {"name":"Gemini Models","buckets":[
    {"id":"gemini-weekly","window":"weekly","remaining_fraction":0.75,
     "reset_time":"2026-12-13T05:17:10Z"},
    {"id":"gemini-5h","window":"5h","remaining_fraction":1,
     "reset_time":"2026-12-06T10:17:10Z"}]},
  {"name":"Claude and GPT models","buckets":[
    {"id":"cg-weekly","window":"weekly","remaining_fraction":1,
     "reset_time":"1970-01-01T00:00:00Z"}]}]}}}
''';

Map<String, Object?> _json(String s) =>
    (jsonDecode(s) as Map).cast<String, Object?>();

void main() {
  test('Codex: the weekly limit, plan and free resets', () {
    final r = ProviderUsageParsers.codex(_json(_codexResult));
    expect(r.provider, ProviderKind.codex);
    expect(r.error, isNull);
    expect(r.plan, 'prolite');
    expect(r.limits, hasLength(1));
    expect(r.limits.single.name, 'Weekly');
    expect(r.limits.single.percent, 1);
    expect(
      r.limits.single.resetsAt,
      DateTime.fromMillisecondsSinceEpoch(1797011686000, isUtc: true),
    );
    expect(r.note, '2 free limit resets available');
  });

  test('Codex: older versions send only rateLimits', () {
    final json = _json(_codexResult)..remove('rateLimitsByLimitId');
    expect(ProviderUsageParsers.codex(json).limits, hasLength(1));
  });

  test('Antigravity: each model group with its 5-hour and weekly use', () {
    final r = ProviderUsageParsers.antigravity(_json(_agyUsage));
    expect(r.error, isNull);
    expect(
      [for (final l in r.limits) '${l.group} ${l.name} ${l.percent}'],
      [
        'Gemini Models Weekly 25',
        'Gemini Models 5-hour 0',
        'Claude and GPT models Weekly 0',
      ],
    );
    // The epoch means the window has not started: nothing to reset.
    expect(r.limits.last.resetsAt, isNull);
    expect(r.limits.first.resetsAt, DateTime.utc(2026, 12, 13, 5, 17, 10));
  });

  test('window names', () {
    expect(ProviderUsageParsers.windowName(300), '5-hour');
    expect(ProviderUsageParsers.windowName(10080), 'Weekly');
    expect(ProviderUsageParsers.windowName(1440), '1-day');
    expect(ProviderUsageParsers.windowName(120), '2-hour');
    expect(ProviderUsageParsers.windowName(null), 'Limit');
  });

  group('Claude limits', () {
    late Directory dir;
    late ClaudeLimitsStore store;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('cf_claude_limits');
      store = ClaudeLimitsStore(file: File('${dir.path}/claude_limits.json'));
    });
    tearDown(() => dir.delete(recursive: true));

    test('before any reply it says how to get them', () async {
      final r = await ProviderUsageService(claudeLimits: store).claude();
      expect(r.limits, isEmpty);
      expect(r.error, contains('send a message in a Claude chat'));
    });

    test('the last reported limits are kept and merged', () async {
      await store.record(
        const UsageSnapshot(
          fiveHour: UsageWindow(utilization: 0.11),
          sevenDay: UsageWindow(utilization: 0.16),
        ).toJson(),
      );
      // A context-only report changes nothing; a newer 5-hour one updates it.
      await store.record(const UsageSnapshot(contextTokens: 5).toJson());
      await store.record(
        const UsageSnapshot(fiveHour: UsageWindow(utilization: 0.2)).toJson(),
      );
      final r = await ProviderUsageService(claudeLimits: store).claude();
      expect(
        [for (final l in r.limits) '${l.name} ${l.percent}'],
        ['5-hour 20', 'Weekly 16'],
      );
      expect(r.asOf, isNotNull);
    });
  });

  test('a missing CLI is reported, not thrown', () async {
    final dir = await Directory.systemTemp.createTemp('cf_usage_missing');
    addTearDown(() => dir.delete(recursive: true));
    final reports = await ProviderUsageService(
      claudeLimits: ClaudeLimitsStore(file: File('${dir.path}/c.json')),
      codexPath: '/nonexistent/codex',
      agyPath: '/nonexistent/agy',
    ).readAll();
    expect(
      [for (final r in reports) r.provider],
      [ProviderKind.claudeCode, ProviderKind.codex, ProviderKind.antigravity],
    );
    expect(reports[1].error, 'Codex is not installed on this computer.');
    expect(reports[2].error, 'Antigravity is not installed on this computer.');
  });

  test(
    'live: the real Codex and Antigravity limits',
    () async {
      final dir = await Directory.systemTemp.createTemp('cf_usage_live');
      addTearDown(() => dir.delete(recursive: true));
      final reports = await ProviderUsageService(
        claudeLimits: ClaudeLimitsStore(file: File('${dir.path}/c.json')),
      ).readAll();
      for (final r in reports) {
        stdout.writeln(
          '${r.label} plan=${r.plan} error=${r.error} '
          '${[for (final l in r.limits) '${l.group ?? ''} ${l.name} ${l.percent}%']}',
        );
      }
      expect(reports[1].error, isNull);
      expect(reports[1].limits, isNotEmpty);
      expect(reports[2].error, isNull);
      expect(reports[2].limits, isNotEmpty);
    },
    skip: Platform.environment['CODEFUSION_LIVE_USAGE'] == '1'
        ? false
        : 'set CODEFUSION_LIVE_USAGE=1',
    timeout: const Timeout(Duration(minutes: 1)),
  );
}
