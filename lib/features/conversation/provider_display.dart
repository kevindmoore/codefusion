import 'package:core/core.dart';

typedef ModelOption = ({String id, String label, List<String> levels});

String formatEffortLabel(String effort) => switch (effort) {
  'low' => 'Low',
  'medium' => 'Medium',
  'high' => 'High',
  'xhigh' => 'XHigh',
  'max' => 'Max',
  _ => effort,
};

extension ProviderKindDisplay on ProviderKind {
  static const _defaultLevels = ['low', 'medium', 'high', 'xhigh', 'max'];
  static const _agyLevels = ['low', 'medium', 'high'];

  String get displayName => switch (this) {
    ProviderKind.claudeCode => 'Claude',
    ProviderKind.codex => 'Codex',
    ProviderKind.antigravity => 'Antigravity',
    ProviderKind.openCode => 'OpenCode',
    ProviderKind.lmStudio => 'LM Studio',
  };

  List<ModelOption> get fallbackModels => switch (this) {
    ProviderKind.claudeCode => const [
      // First is the default for new chats.
      (id: 'opus', label: 'Claude Opus 5.5', levels: _defaultLevels),
      (id: 'sonnet', label: 'Claude Sonnet 5.5', levels: _defaultLevels),
      (id: 'fable', label: 'Claude Fable 5.2', levels: _defaultLevels),
      (id: 'haiku', label: 'Claude Haiku 5.5', levels: _defaultLevels),
    ],
    ProviderKind.codex => const [
      (id: 'gpt-6.2-sol', label: 'GPT-6.2-Sol', levels: _defaultLevels),
    ],
    ProviderKind.antigravity => const [
      (id: 'gemini-4-hydrogen', label: 'Gemini 4 Hydrogen', levels: _agyLevels),
      (id: 'gemini-4-neon', label: 'Gemini 4 Neon', levels: _agyLevels),
      (id: 'claude-sonnet-5-5', label: 'Claude Sonnet 5.5', levels: _agyLevels),
      (id: 'claude-opus-5-5', label: 'Claude Opus 5.5', levels: _agyLevels),
    ],
    ProviderKind.openCode => const [
      (id: 'google/gemini-4-argon', label: 'google/gemini-4-argon', levels: []),
    ],
    ProviderKind.lmStudio => const [
      (id: 'local-model', label: 'Local Model', levels: []),
    ],
  };
}
