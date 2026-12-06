import 'package:core/src/models/conversation.dart';

/// One routing-table cell: which provider, model and effort run a turn.
typedef RoutingTarget = ({ProviderKind provider, String model, String? effort});

/// The Auto-mode routing table as plain data: for each kind of work, four
/// cells (tier 1 to 4). A cell is `provider/model:effort`, for example
/// `claudeCode/opus:high`, `codex/gpt-6.2-sol:medium` or
/// `antigravity/gemini-4-neon:low`. The effort is optional for providers
/// without effort levels. A cell without a provider (`opus:high`) means
/// Claude Code, which is how tables saved before 2026-12-03 read.
///
/// The defaults follow Kevin's model guide (2026-12-03), which ranks the
/// Claude models. The user's edits are stored in
/// `RouterEndpointConfig.routingTable` and override cell by cell; anything
/// missing or invalid falls back to the default cell.
class RoutingCells {
  const RoutingCells._();

  static const kinds = ['question', 'mechanical', 'build', 'debug', 'design'];
  static const claudeModels = ['haiku', 'sonnet', 'opus', 'fable'];
  static const efforts = ['low', 'medium', 'high', 'xhigh', 'max'];

  static const defaults = <String, List<String>>{
    'question': [
      'claudeCode/haiku:medium',
      'claudeCode/sonnet:medium',
      'claudeCode/opus:high',
      'claudeCode/opus:high',
    ],
    'mechanical': [
      'claudeCode/haiku:medium',
      'claudeCode/sonnet:medium',
      'claudeCode/sonnet:high',
      'claudeCode/opus:high',
    ],
    'build': [
      'claudeCode/sonnet:medium',
      'claudeCode/sonnet:medium',
      'claudeCode/opus:high',
      'claudeCode/opus:xhigh',
    ],
    'debug': [
      'claudeCode/sonnet:medium',
      'claudeCode/sonnet:high',
      'claudeCode/opus:high',
      'claudeCode/fable:high',
    ],
    'design': [
      'claudeCode/sonnet:medium',
      'claudeCode/opus:high',
      'claudeCode/opus:high',
      'claudeCode/fable:high',
    ],
  };

  /// Parses a cell, or returns `null` if it is not valid.
  static RoutingTarget? parse(String cell) {
    var provider = ProviderKind.claudeCode;
    var rest = cell.trim();
    final slash = rest.indexOf('/');
    if (slash > 0) {
      final named = ProviderKind.values
          .where((p) => p.name == rest.substring(0, slash))
          .firstOrNull;
      if (named != null) {
        provider = named;
        rest = rest.substring(slash + 1);
      }
    }
    String? effort;
    final colon = rest.lastIndexOf(':');
    if (colon > 0 && efforts.contains(rest.substring(colon + 1))) {
      effort = rest.substring(colon + 1);
      rest = rest.substring(0, colon);
    }
    if (rest.isEmpty || rest.contains(' ')) return null;
    if (provider == ProviderKind.claudeCode &&
        (!claudeModels.contains(rest) || effort == null)) {
      return null;
    }
    return (provider: provider, model: rest, effort: effort);
  }

  static String format(RoutingTarget t) =>
      '${t.provider.name}/${t.model}${t.effort == null ? '' : ':${t.effort}'}';

  static bool isValidCell(String cell) => parse(cell) != null;

  /// Defaults with the user's valid [overrides] applied cell by cell.
  static Map<String, List<String>> effective(
    Map<String, List<String>> overrides,
  ) => {
    for (final kind in kinds)
      kind: [
        for (var i = 0; i < 4; i++)
          _pick(overrides[kind], i) ?? defaults[kind]![i],
      ],
  };

  static String? _pick(List<String>? row, int i) =>
      row != null && i < row.length && isValidCell(row[i]) ? row[i] : null;

  /// Only the rows that differ from the defaults, for compact storage.
  /// Cells are compared by meaning, so `opus:high` equals
  /// `claudeCode/opus:high`.
  static Map<String, List<String>> diff(Map<String, List<String>> table) {
    final full = effective(table);
    return {
      for (final kind in kinds)
        if (!_sameRow(full[kind]!, defaults[kind]!)) kind: full[kind]!,
    };
  }

  static bool _sameRow(List<String> a, List<String> b) {
    for (var i = 0; i < 4; i++) {
      if (parse(a[i]) != parse(b[i])) return false;
    }
    return true;
  }
}
