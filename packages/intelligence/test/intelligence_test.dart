import 'dart:io';

import 'package:core/core.dart';
import 'package:intelligence/intelligence.dart';
import 'package:test/test.dart';

void main() {
  test('LifeOsAdapter degrades gracefully when LifeOS is absent', () async {
    final adapter = LifeOsAdapter(
      lifeosRoot: '/tmp/nonexistent_lifeos_dir_12345',
    );
    final status = await adapter.detectStatus(
      enabled: true,
      mode: IntelligenceMode.wrapped,
    );
    expect(status.isInstalled, isFalse);
    expect(status.isEnabled, isFalse);
    expect(status.mode, IntelligenceMode.standard);
    expect(
      await adapter.buildSystemPromptAppend(
        provider: ProviderKind.claudeCode,
        projectRoot: '/tmp',
      ),
      isNull,
    );
  });

  test('LifeOsAdapter detects installed LifeOS and reports honest per-provider capabilities', () async {
    final tempDir = await Directory.systemTemp.createTemp('lifeos_mock_');
    try {
      await File('${tempDir.path}/VERSION').writeAsString('8.761.0\n');
      await File('${tempDir.path}/LIFEOS_SYSTEM_PROMPT.md')
          .writeAsString('LifeOS Rules');

      final adapter = LifeOsAdapter(lifeosRoot: tempDir.path);
      final status = await adapter.detectStatus(
        enabled: true,
        mode: IntelligenceMode.supervised,
      );
      expect(status.isInstalled, isTrue);
      expect(status.isEnabled, isTrue);
      expect(status.version, '8.761.0');
      expect(status.mode, IntelligenceMode.supervised);

      final claudeCap = status.capabilities.firstWhere(
        (c) => c.provider == ProviderKind.claudeCode,
      );
      final codexCap = status.capabilities.firstWhere(
        (c) => c.provider == ProviderKind.codex,
      );
      expect(claudeCap.supportsFullIntegration, isTrue);
      expect(codexCap.supportsFullIntegration, isFalse);
      expect(codexCap.supportsWrappedContext, isTrue);
    } finally {
      await tempDir.delete(recursive: true);
    }
  });

  test('StandardContextCompiler builds concise context without external intelligence', () {
    final compiled = StandardContextCompiler.compile(
      projectMarkdownRules: 'Use Signals and Drift.',
      relevantEntries: [
        MemoryEntry(
          id: 'm1',
          scope: MemoryScope.projectDecision,
          title: 'State Management',
          content: 'Prefer SignalBuilder over Watch.',
          source: 'codefusion',
          updatedAt: DateTime.now().toUtc(),
        ),
      ],
    );
    expect(compiled, contains('Use Signals and Drift.'));
    expect(compiled, contains('[projectDecision] State Management'));
  });

  test('LifeOS prompt is whole for Claude and cut at a paragraph for wrapped providers', () async {
    final tempDir = await Directory.systemTemp.createTemp('lifeos_full_');
    try {
      final para = '${'x' * 1500}\n\n';
      final content = '$para$para${para}TAIL-MARKER';
      await File('${tempDir.path}/LIFEOS_SYSTEM_PROMPT.md')
          .writeAsString(content);
      final adapter = LifeOsAdapter(lifeosRoot: tempDir.path);

      final claude = await adapter.buildSystemPromptAppend(
        provider: ProviderKind.claudeCode,
        projectRoot: '/tmp',
      );
      expect(claude, content);

      final codex = await adapter.buildSystemPromptAppend(
        provider: ProviderKind.codex,
        projectRoot: '/tmp',
      );
      expect(codex!.length, lessThanOrEqualTo(LifeOsAdapter.wrappedMaxChars));
      expect(codex, '${'x' * 1500}\n\n${'x' * 1500}');
    } finally {
      await tempDir.delete(recursive: true);
    }
  });
}
