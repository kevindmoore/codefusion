import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/src/acp_adapter.dart';
import 'package:providers/src/claude_adapter.dart';
import 'package:providers/src/codex_adapter.dart';
import 'package:providers/src/lm_studio_adapter.dart';
import 'package:providers/src/provider_adapter.dart';

export 'src/acp_adapter.dart';
export 'src/claude_adapter.dart';
export 'src/codex_adapter.dart';
export 'src/lm_studio_adapter.dart';
export 'src/provider_adapter.dart';

ProviderRegistry createDefaultProviderRegistry() {
  final home = Platform.environment['HOME'] ?? '';
  final agyPath = File('$home/.local/bin/agy').existsSync()
      ? '$home/.local/bin/agy'
      : 'agy';
  return ProviderRegistry()
    ..register(ClaudeCodeAdapter())
    ..register(CodexAdapter())
    ..register(
      AcpProviderAdapter(
        kind: ProviderKind.antigravity,
        displayName: 'Antigravity',
        executablePath: agyPath,
      ),
    )
    ..register(
      AcpProviderAdapter(
        kind: ProviderKind.openCode,
        displayName: 'OpenCode',
        executablePath: 'opencode',
      ),
    )
    ..register(LmStudioAdapter());
}
