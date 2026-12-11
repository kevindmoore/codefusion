import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/setup_install_dialog.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the setup screen. [firstRun] adds the welcome text and saves
/// "setup done" when the user presses Finish (or Skip).
Future<void> showSetupDialog(
  BuildContext context,
  WorkspaceStore store, {
  bool firstRun = false,
  List<SetupItem>? initialItems,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !firstRun,
    builder: (_) => SetupDialog(
      store: store,
      firstRun: firstRun,
      initialItems: initialItems,
    ),
  );
}

/// Shows which AI coding tools, local model server and project tools this
/// Mac has, where they were found, and how to get the missing ones.
class SetupDialog extends StatefulWidget {
  const SetupDialog({
    super.key,
    required this.store,
    this.firstRun = false,
    this.initialItems,
  });

  final WorkspaceStore store;
  final bool firstRun;
  final List<SetupItem>? initialItems;

  @override
  State<SetupDialog> createState() => _SetupDialogState();
}

class _SetupDialogState extends State<SetupDialog> {
  List<SetupItem>? _items;
  String? _error;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _items = widget.initialItems;
    if (_items == null) _check();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final status = await widget.store.client.setupStatus();
      if (!mounted) return;
      setState(() => _items = status.items);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = 'Could not check this ${PlatformInfo.computer}: $e',
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _install(SetupItem item) async {
    final ran = await showSetupInstallDialog(
      context,
      widget.store.client,
      item,
    );
    if (ran && mounted) await _check();
  }

  Future<void> _finish() async {
    if (widget.firstRun) {
      try {
        await widget.store.client.completeSetup();
      } catch (_) {
        // Not saved: the screen simply shows again next time.
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? const <SetupItem>[];
    final readyProviders = items
        .where(
          (i) =>
              i.kind == SetupItemKind.provider &&
              i.state == SetupItemState.ready,
        )
        .length;
    List<SetupItem> of(SetupItemKind kind) => [
      for (final i in items)
        if (i.kind == kind) i,
    ];

    return AlertDialog(
      title: Text(widget.firstRun ? 'Welcome to CodeFusion' : 'Setup'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.firstRun
                    ? 'CodeFusion drives AI coding tools you install and sign '
                          'in to. Here is what this ${PlatformInfo.computer} has. You need at least '
                          'one AI tool; the rest are optional.'
                    : 'What this ${PlatformInfo.computer} has for CodeFusion.',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              if (_items == null && _error == null)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_items != null) ...[
                const _Heading('AI coding tools'),
                for (final i in of(SetupItemKind.provider))
                  _SetupRow(item: i, onInstall: () => _install(i)),
                const _Heading('Local models'),
                for (final i in of(SetupItemKind.modelServer))
                  _SetupRow(item: i),
                const _Heading('Project tools'),
                for (final i in of(SetupItemKind.tool))
                  _SetupRow(item: i, onInstall: () => _install(i)),
                if (readyProviders == 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'No AI coding tool was found. Install one above, '
                      'then press Check again.',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.cfColors.warning,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _checking ? null : _check,
          icon: _checking
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh, size: 16),
          label: const Text('Check again'),
        ),
        if (widget.firstRun && readyProviders == 0)
          TextButton(onPressed: _finish, child: const Text('Skip for now')),
        FilledButton(
          onPressed: _finish,
          child: Text(widget.firstRun ? 'Finish' : 'Close'),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
    ),
  );
}

class _SetupRow extends StatelessWidget {
  const _SetupRow({required this.item, this.onInstall});

  final SetupItem item;

  /// Runs [SetupItem.installCommand]; only rows that have one show Install.
  final VoidCallback? onInstall;

  @override
  Widget build(BuildContext context) {
    final colors = context.cfColors;
    final (icon, color, label) = switch (item.state) {
      SetupItemState.ready => (Icons.check_circle, colors.added, 'Ready'),
      SetupItemState.missing => (
        Icons.radio_button_unchecked,
        colors.warning,
        'Not found',
      ),
      SetupItemState.broken => (Icons.error_outline, colors.removed, 'Broken'),
    };
    final facts = [?item.version, ?item.location].join(' · ');
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color, size: 20),
      title: Row(
        children: [
          Text(item.name, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(fontSize: 11, color: color)),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (facts.isNotEmpty)
            SelectableText(facts, style: const TextStyle(fontSize: 11)),
          if (item.detail != null)
            Text(item.detail!, style: const TextStyle(fontSize: 11)),
        ],
      ),
      trailing: item.state == SetupItemState.ready
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.installCommand != null && onInstall != null)
                  FilledButton.tonal(
                    key: ValueKey('setup-install-${item.id}'),
                    onPressed: onInstall,
                    child: const Text(
                      'Install',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.copy, size: 14),
                  label: const Text(
                    'Install page',
                    style: TextStyle(fontSize: 11),
                  ),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: item.docsUrl));
                    if (!context.mounted) return;
                    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                      SnackBar(content: Text('Copied ${item.docsUrl}')),
                    );
                  },
                ),
              ],
            ),
    );
  }
}
