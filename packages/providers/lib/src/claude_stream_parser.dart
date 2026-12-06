import 'dart:convert';

import 'package:core/core.dart';

/// Stateless/stateful parser for Claude Code `stream-json` stdout frames.
class ClaudeStreamParser {
  static AgentEvent? parseLine(String conversationId, String line) {
    final events = parseEvents(conversationId, line);
    return events.isEmpty ? null : events.first;
  }

  static List<AgentEvent> parseEvents(String conversationId, String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('{')) return const [];
    try {
      final raw = jsonDecode(trimmed);
      if (raw is! Map) return const [];
      return parseMap(conversationId, raw.cast<String, Object?>());
    } catch (_) {
      return const [];
    }
  }

  static List<AgentEvent> parseMap(
    String conversationId,
    Map<String, Object?> json, {
    Map<String, String>? toolNamesByUseId,
    Map<String, String>? toolInputsByUseId,
  }) {
    final events = <AgentEvent>[];
    final type = json['type'] as String?;
    final subtype = json['subtype'] as String?;

    if (type == 'system' && subtype == 'init') {
      final sessionId = json['session_id'] as String?;
      if (sessionId != null) {
        events.add(
          AgentEvent(
            conversationId: conversationId,
            kind: AgentEventKind.sessionBound,
            nativeSessionId: sessionId,
          ),
        );
      }
      return events;
    }

    if (type == 'assistant') {
      final message = (json['message'] as Map?)?.cast<String, Object?>();
      // A sub-agent's (Task tool's) own messages are its working, not the
      // reply: its result reaches the main thread as the Task tool's output.
      final fromSubAgent = json['parent_tool_use_id'] != null;
      final content = fromSubAgent
          ? const <Object?>[]
          : (message?['content'] as List?) ?? const [];
      for (final item in content) {
        if (item is Map) {
          final itemType = item['type'] as String?;
          if (itemType == 'text') {
            events.add(
              AgentEvent(
                conversationId: conversationId,
                kind: AgentEventKind.textDelta,
                text: item['text'] as String? ?? '',
              ),
            );
          } else if (itemType == 'tool_use') {
            final toolUseId = item['id'] as String?;
            final name = item['name'] as String? ?? 'tool';
            final inputJson = jsonEncode(item['input'] ?? const {});
            if (toolUseId != null) {
              toolNamesByUseId?[toolUseId] = name;
              toolInputsByUseId?[toolUseId] = inputJson;
            }
            events.add(
              AgentEvent(
                conversationId: conversationId,
                kind: AgentEventKind.toolCall,
                toolName: name,
                toolInput: inputJson,
              ),
            );
          }
        }
      }
      // Sub-agents run their own context; only the main thread's size counts.
      if (!fromSubAgent) {
        final usage = _contextUsage(message);
        if (usage != null) {
          events.add(
            AgentEvent(
              conversationId: conversationId,
              kind: AgentEventKind.usage,
              usage: usage.toJson(),
            ),
          );
        }
      }
      return events;
    }

    if (type == 'rate_limit_event') {
      final usage = _limitUsage(json['rate_limit_info']);
      if (usage != null) {
        events.add(
          AgentEvent(
            conversationId: conversationId,
            kind: AgentEventKind.usage,
            usage: usage.toJson(),
          ),
        );
      }
      return events;
    }

    if (type == 'user') {
      final message = (json['message'] as Map?)?.cast<String, Object?>();
      final content = (message?['content'] as List?) ?? const [];
      for (final item in content) {
        if (item is Map &&
            item['type'] == 'tool_result' &&
            item['is_error'] == true) {
          final errMsg = _extractToolResultText(item['content']);
          if (errMsg.isNotEmpty) {
            final toolUseId = item['tool_use_id'] as String?;
            final resolvedToolName =
                toolUseId != null && toolNamesByUseId != null
                ? toolNamesByUseId[toolUseId]
                : null;
            final resolvedToolInput =
                toolUseId != null && toolInputsByUseId != null
                ? toolInputsByUseId[toolUseId]
                : null;
            events.add(
              AgentEvent(
                conversationId: conversationId,
                kind: AgentEventKind.toolError,
                toolName: resolvedToolName,
                toolInput: resolvedToolInput,
                errorMessage: errMsg,
              ),
            );
          }
        }
      }
      return events;
    }

    if (type == 'result') {
      final window = _contextWindow(json['modelUsage']);
      if (window != null) {
        events.add(
          AgentEvent(
            conversationId: conversationId,
            kind: AgentEventKind.usage,
            usage: UsageSnapshot(contextWindow: window).toJson(),
          ),
        );
      }
      final denials = json['permission_denials'];
      if (denials is List) {
        for (final denial in denials) {
          if (denial is Map) {
            final toolName = denial['tool_name'] as String? ?? 'Tool';
            final input = denial['tool_input'];
            final inputStr = input != null ? jsonEncode(input) : null;
            final param = extractPrimaryParam(input);
            final message = param != null && param.isNotEmpty
                ? 'Permission denied: $toolName($param)'
                : 'Permission denied: $toolName';
            events.add(
              AgentEvent(
                conversationId: conversationId,
                kind: AgentEventKind.toolError,
                toolName: toolName,
                toolInput: inputStr,
                errorMessage: message,
              ),
            );
          }
        }
      }
      if (json['is_error'] == true) {
        final resultText = json['result'] as String?;
        final errors = json['errors'];
        final errMsg = (resultText != null && resultText.trim().isNotEmpty)
            ? resultText.trim()
            : (errors is List && errors.isNotEmpty
                  ? errors.join('\n')
                  : 'Claude reported an error');
        events.add(
          AgentEvent(
            conversationId: conversationId,
            kind: AgentEventKind.toolError,
            errorMessage: errMsg,
          ),
        );
      }
    }

    return events;
  }

  /// Tokens the conversation occupies after this reply: everything sent
  /// (fresh and cached) plus what the model just wrote.
  static UsageSnapshot? _contextUsage(Map<String, Object?>? message) {
    final usage = message?['usage'];
    if (usage is! Map) return null;
    int count(String key) => (usage[key] as num?)?.toInt() ?? 0;
    final total =
        count('input_tokens') +
        count('cache_creation_input_tokens') +
        count('cache_read_input_tokens') +
        count('output_tokens');
    if (total <= 0) return null;
    return UsageSnapshot(
      contextTokens: total,
      model: message?['model'] as String?,
    );
  }

  /// The 5-hour and 7-day subscription windows from a `rate_limit_event`
  /// (`utilization` is a 0 to 1 fraction, `resetsAt` epoch seconds).
  static UsageSnapshot? _limitUsage(Object? info) {
    if (info is! Map) return null;
    final windows = info['unifiedWindows'];
    UsageWindow? read(String key) {
      final w = windows is Map ? windows[key] : null;
      if (w is! Map || w['utilization'] is! num) return null;
      final resets = w['resetsAt'];
      return UsageWindow(
        utilization: (w['utilization'] as num).toDouble(),
        resetsAt: resets is num
            ? DateTime.fromMillisecondsSinceEpoch(
                resets.toInt() * 1000,
                isUtc: true,
              )
            : null,
      );
    }

    final fiveHour = read('five_hour');
    final sevenDay = read('seven_day');
    if (fiveHour == null && sevenDay == null) return null;
    return UsageSnapshot(fiveHour: fiveHour, sevenDay: sevenDay);
  }

  /// The context size from a result's `modelUsage`; the largest when
  /// sub-agents used other models.
  static int? _contextWindow(Object? modelUsage) {
    if (modelUsage is! Map) return null;
    int? best;
    for (final entry in modelUsage.values) {
      final size = entry is Map
          ? (entry['contextWindow'] as num?)?.toInt()
          : null;
      if (size != null && (best == null || size > best)) best = size;
    }
    return best;
  }

  /// Extracts the primary human-readable parameter (command, path, url, etc.)
  /// from a tool input map for concise error messages.
  static String? extractPrimaryParam(Object? input) {
    if (input is String && input.trim().isNotEmpty) return input.trim();
    if (input is Map) {
      for (final key in const [
        'command',
        'cmd',
        'file_path',
        'path',
        'url',
        'pattern',
        'query',
      ]) {
        final val = input[key];
        if (val is String && val.trim().isNotEmpty) {
          return val.trim();
        }
      }
      if (input.isNotEmpty) {
        return jsonEncode(input);
      }
    }
    return null;
  }

  static String _extractToolResultText(Object? content) {
    if (content is String) return content.trim();
    if (content is List) {
      final parts = <String>[];
      for (final part in content) {
        if (part is Map && part['type'] == 'text') {
          final text = part['text'] as String?;
          if (text != null && text.trim().isNotEmpty) {
            parts.add(text.trim());
          }
        }
      }
      return parts.join('\n');
    }
    return '';
  }
}
