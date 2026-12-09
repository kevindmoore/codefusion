import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Prompts the user to renew an expired or missing provider CLI login.
/// Returns `true` when the user chooses to run [command] in the Terminal.
Future<bool> showProviderAuthPromptDialog(
  BuildContext context, {
  required ProviderKind provider,
  required String command,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) =>
        ProviderAuthPromptDialog(provider: provider, command: command),
  );
  return result == true;
}

class ProviderAuthPromptDialog extends StatelessWidget {
  const ProviderAuthPromptDialog({
    super.key,
    required this.provider,
    required this.command,
  });

  final ProviderKind provider;
  final String command;

  @override
  Widget build(BuildContext context) {
    final name = provider.displayName;
    return AlertDialog(
      icon: const Icon(Icons.login),
      title: Text('$name sign-in required'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Text(
          'Your $name login expired and needs to be renewed.\n\n'
          'Click Sign in to run "$command" in the Terminal (it will open '
          'sign-in in your browser). Once signed in, click Retry on the error.',
          style: const TextStyle(fontSize: 13),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Later'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.login, size: 16),
          label: const Text('Sign in'),
        ),
      ],
    );
  }
}
