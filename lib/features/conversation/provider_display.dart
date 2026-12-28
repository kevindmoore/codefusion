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
  static const _grokLevels = ['low', 'medium', 'high', 'xhigh'];

  String get displayName => switch (this) {
    ProviderKind.claudeCode => 'Claude',
    ProviderKind.codex => 'Codex',
    ProviderKind.antigravity => 'Antigravity',
    ProviderKind.grok => 'Grok',
    ProviderKind.openCode => 'OpenCode',
    ProviderKind.lmStudio => 'LM Studio',
  };

  /// The models to offer: [discovered] by the Host, else the fallback list.
  /// [saved] stays in the list even when neither has it, such as a version
  /// that was dropped, or one not discovered yet.
  List<ModelOption> modelsToOffer(
    List<ModelOption>? discovered, {
    String? saved,
  }) {
    final models = discovered ?? fallbackModels;
    if (saved == null || saved.isEmpty || models.any((m) => m.id == saved)) {
      return models;
    }
    return [...models, (id: saved, label: saved, levels: const [])];
  }

  /// Splits [models] into the ones shown first and the earlier versions,
  /// shown apart. Claude's current models go by alias (`opus`), its earlier
  /// ones by full id (`claude-opus-5-5`); other providers aren't split.
  ({List<ModelOption> current, List<ModelOption> earlier}) splitEarlier(
    List<ModelOption> models,
  ) {
    bool isEarlier(ModelOption m) =>
        this == ProviderKind.claudeCode && m.id.startsWith('claude-');
    final current = [
      for (final m in models)
        if (!isEarlier(m)) m,
    ];
    if (current.isEmpty) return (current: models, earlier: const []);
    return (
      current: current,
      earlier: [
        for (final m in models)
          if (isEarlier(m)) m,
      ],
    );
  }

  List<ModelOption> get fallbackModels => switch (this) {
    // Shown only until the Host sends Claude Code's own list, which names
    // the version each alias runs; so no versions here to go out of date.
    ProviderKind.claudeCode => const [
      // First is the default for new chats.
      (id: 'opus', label: 'Claude Opus', levels: _defaultLevels),
      (id: 'sonnet', label: 'Claude Sonnet', levels: _defaultLevels),
      (id: 'fable', label: 'Claude Fable', levels: _defaultLevels),
      (id: 'haiku', label: 'Claude Haiku', levels: _defaultLevels),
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
    ProviderKind.grok => const [
      (id: 'grok-4.7', label: 'Grok 4.7', levels: _grokLevels),
      (id: 'grok-4.6', label: 'Grok 4.6', levels: _grokLevels),
    ],
    ProviderKind.openCode => const [
      (id: 'google/gemini-4-argon', label: 'google/gemini-4-argon', levels: []),
    ],
    ProviderKind.lmStudio => const [
      (id: 'local-model', label: 'Local Model', levels: []),
    ],
  };
}
