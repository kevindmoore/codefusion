import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [item]'s install command, and once the user agrees, runs it on the
/// Host and shows its output as it comes. Answers whether it was run.
Future<bool> showSetupInstallDialog(
  BuildContext context,
  HostClient client,
  SetupItem item,
) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SetupInstallDialog(client: client, item: item),
    ) ??
    false;

/// Installs one setup row with its vendor's installer, in three steps: the
/// command to agree to, its live output, and the result.
class SetupInstallDialog extends StatefulWidget {
  const SetupInstallDialog({
    super.key,
    required this.client,
    required this.item,
  });

  final HostClient client;
  final SetupItem item;

  @override
  State<SetupInstallDialog> createState() => _SetupInstallDialogState();
}

enum _Step { confirm, running, done }

class _SetupInstallDialogState extends State<SetupInstallDialog> {
  var _step = _Step.confirm;
  final _output = StringBuffer();
  final _scroll = ScrollController();
  String? _result;
  bool _ok = false;
  bool _cancelling = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _append(String text) {
    if (!mounted) return;
    setState(() => _output.write(text));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _install() async {
    setState(() => _step = _Step.running);
    final name = widget.item.name;
    try {
      final r = await widget.client.installSetupItem(widget.item.id, _append);
      _ok = r.item.state == SetupItemState.ready;
      _result = r.cancelled
          ? 'Install cancelled.'
          : _ok
          ? '$name is installed (${r.item.version ?? 'ready'}).'
                '${r.signIn == null ? '' : ' Sign in before first use: '
                          'open a terminal and run `${r.signIn}`.'}'
          : r.exitCode == 0
          ? 'The installer finished, but $name was not found afterwards. '
                'It may need a new terminal or a restart of the Host.'
          : 'The installer failed (exit ${r.exitCode}). See the output above.';
    } catch (e) {
      _result = 'Could not install $name: $e';
    }
    if (mounted) setState(() => _step = _Step.done);
  }

  Future<void> _cancel() async {
    setState(() => _cancelling = true);
    try {
      await widget.client.cancelSetupInstall(widget.item.id);
    } catch (_) {
      // The install answers anyway once it stops.
    }
  }

  /// winget says "The installer will request to run as administrator.
  /// Expect a prompt." Windows opens that prompt behind other windows,
  /// because the Host that asks has no window of its own.
  bool get _awaitingAdmin {
    if (_step != _Step.running) return false;
    final out = _output.toString().toLowerCase();
    return out.contains('run as administrator') ||
        out.contains('expect a prompt');
  }

  @override
  Widget build(BuildContext context) {
    final command = widget.item.installCommand ?? '';
    // winget installers may install for every user and ask an administrator.
    final forUserOnly = !command.contains('winget');
    final mono = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: 11,
      color: Theme.of(context).colorScheme.onSurface,
    );
    return AlertDialog(
      title: Text('Install ${widget.item.name}'),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_step == _Step.confirm) ...[
              Text(
                'This downloads and runs ${widget.item.name}\'s own '
                'installer on your ${PlatformInfo.computer}'
                '${forUserOnly ? ', for your user only' : ''}:',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: SelectableText(command, style: mono),
              ),
            ] else ...[
              Container(
                height: 240,
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: SelectableText(
                    _output.isEmpty ? 'Starting…' : _output.toString(),
                    style: mono,
                  ),
                ),
              ),
              if (_awaitingAdmin) ...[
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey('setup-install-admin-hint'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    border: Border.all(color: context.cfColors.warning),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.admin_panel_settings_outlined,
                        size: 18,
                        color: context.cfColors.warning,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Windows is asking for administrator permission. '
                          'Its prompt may open behind this window: look for '
                          'a flashing shield icon in the taskbar and click it.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_step == _Step.running) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(),
              ],
              if (_result != null) ...[
                const SizedBox(height: 8),
                Text(
                  _result!,
                  style: TextStyle(
                    fontSize: 12,
                    color: _ok
                        ? context.cfColors.added
                        : context.cfColors.warning,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
      actions: switch (_step) {
        _Step.confirm => [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: _install, child: const Text('Install')),
        ],
        _Step.running => [
          TextButton(
            onPressed: _cancelling ? null : _cancel,
            child: Text(_cancelling ? 'Stopping…' : 'Stop'),
          ),
        ],
        _Step.done => [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Close'),
          ),
        ],
      },
    );
  }
}
