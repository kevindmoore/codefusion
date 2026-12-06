import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

// Frames captured from a real `claude -p --output-format stream-json` run
// (Claude Code 2.1.335), trimmed to the fields the parser reads.
const _assistant =
    '{"type":"assistant","message":{"model":"claude-haiku-5-5","content":'
    '[{"type":"text","text":"ok"}],"usage":{"input_tokens":2,'
    '"cache_creation_input_tokens":7714,"cache_read_input_tokens":12027,'
    '"output_tokens":4}},"parent_tool_use_id":null}';

const _rateLimit =
    '{"type":"rate_limit_event","rate_limit_info":{"status":"allowed",'
    '"resetsAt":1796413800,"rateLimitType":"five_hour","unifiedWindows":'
    '{"five_hour":{"utilization":0.33,"resetsAt":1796413800,"status":'
    '"allowed"},"seven_day":{"utilization":0.14,"resetsAt":1796864400,'
    '"status":"allowed"}}}}';

const _result =
    '{"type":"result","subtype":"success","is_error":false,"modelUsage":'
    '{"claude-haiku-5-5":{"inputTokens":2,"contextWindow":1000000}},'
    '"permission_denials":[]}';

UsageSnapshot _usageOf(List<AgentEvent> events) {
  final usage = events.where((e) => e.kind == AgentEventKind.usage).single;
  return UsageSnapshot.fromJson(usage.usage!);
}

void main() {
  test('a reply reports how many tokens the conversation occupies', () {
    final events = ClaudeStreamParser.parseEvents('c1', _assistant);
    expect(events.first.kind, AgentEventKind.textDelta);
    final usage = _usageOf(events);
    expect(usage.contextTokens, 2 + 7714 + 12027 + 4);
    expect(usage.model, 'claude-haiku-5-5');
  });

  test('a sub-agent reply does not change the context size', () {
    final sub = _assistant.replaceFirst(
      '"parent_tool_use_id":null',
      '"parent_tool_use_id":"toolu_1"',
    );
    final events = ClaudeStreamParser.parseEvents('c1', sub);
    expect(events.where((e) => e.kind == AgentEventKind.usage), isEmpty);
  });

  test('rate_limit_event gives the 5-hour and 7-day windows', () {
    final usage = _usageOf(ClaudeStreamParser.parseEvents('c1', _rateLimit));
    expect(usage.fiveHour!.percent, 33);
    expect(usage.sevenDay!.percent, 14);
    expect(
      usage.fiveHour!.resetsAt,
      DateTime.fromMillisecondsSinceEpoch(1796413800 * 1000, isUtc: true),
    );
  });

  test('the result carries the model context window', () {
    final usage = _usageOf(ClaudeStreamParser.parseEvents('c1', _result));
    expect(usage.contextWindow, 1000000);
  });

  test('reports merge, and the fraction needs both parts', () {
    var snap = const UsageSnapshot();
    snap = snap.merge(
      _usageOf(ClaudeStreamParser.parseEvents('c', _assistant)),
    );
    expect(snap.contextFraction, isNull);
    snap = snap.merge(_usageOf(ClaudeStreamParser.parseEvents('c', _result)));
    snap = snap.merge(
      _usageOf(ClaudeStreamParser.parseEvents('c', _rateLimit)),
    );
    expect(snap.contextFraction, closeTo(0.0197, 0.0001));
    expect(snap.fiveHour!.percent, 33);
    expect(snap.model, 'claude-haiku-5-5');
  });

  test('a malformed limit event is ignored', () {
    expect(
      ClaudeStreamParser.parseEvents(
        'c1',
        '{"type":"rate_limit_event","rate_limit_info":{"status":"allowed"}}',
      ),
      isEmpty,
    );
  });
}
