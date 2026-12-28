import 'package:core/core.dart';
import 'package:core/io.dart';
import 'package:providers/src/acp_adapter.dart';
import 'package:providers/src/claude_adapter.dart';
import 'package:providers/src/codex_adapter.dart';
import 'package:providers/src/grok_setup.dart';
import 'package:providers/src/lm_studio_adapter.dart';
import 'package:providers/src/provider_adapter.dart';

export 'src/acp_adapter.dart';
export 'src/acp_agent_setup.dart';
export 'src/acp_permission_answer.dart';
export 'src/claude_adapter.dart';
export 'src/claude_initialize.dart';
export 'src/claude_input_lifetime.dart';
export 'src/claude_settings_composer.dart';
export 'src/claude_stream_parser.dart';
export 'src/codex_adapter.dart';
export 'src/codex_context_window.dart';
export 'src/grok_setup.dart';
export 'src/lm_studio_adapter.dart';
export 'src/provider_adapter.dart';
export 'src/provider_environment.dart';
export 'src/turn_process_registry.dart';

ProviderRegistry createDefaultProviderRegistry() {
  final env = PlatformEnv.current;
  final agyPath =
      env.findExecutable(env.inHome(['.local', 'bin', 'agy'])) ?? 'agy';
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
        kind: ProviderKind.grok,
        displayName: 'Grok',
        executablePath: GrokSetup.executable,
        arguments: GrokSetup.baseArguments,
        setup: const GrokSetup(),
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
