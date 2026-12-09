import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class GitCommitBar extends StatefulWidget {
  const GitCommitBar({super.key, required this.store});

  final WorkspaceStore store;

  @override
  State<GitCommitBar> createState() => _GitCommitBarState();
}

class _GitCommitBarState extends State<GitCommitBar> {
  final _controller = TextEditingController();
  EffectCleanup? _draftEffect;
  String? _statusMessage;
  bool _isError = false;
  bool _isBusy = false;
  bool _isPushing = false;

  @override
  void initState() {
    super.initState();
    _draftEffect = effect(() {
      final draft = widget.store.commitDraftMessage.value;
      if (draft != _controller.text) {
        _controller.value = TextEditingValue(
          text: draft,
          selection: TextSelection.collapsed(offset: draft.length),
        );
      }
    });
  }

  @override
  void dispose() {
    _draftEffect?.call();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _commit({required bool stageAllFirst}) async {
    final msg = _controller.text.trim();
    if (msg.isEmpty) {
      setState(() {
        _isError = true;
        _statusMessage = 'Enter a commit message first.';
      });
      return;
    }
    setState(() {
      _isBusy = true;
      _statusMessage = null;
    });
    try {
      if (stageAllFirst) {
        await widget.store.stageFiles(const []);
      }
      final sha = await widget.store.commitStaged(msg);
      _controller.clear();
      if (mounted) {
        setState(() {
          _isError = false;
          _statusMessage = sha != null && sha.isNotEmpty
              ? 'Committed $sha'
              : 'Committed';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isError = true;
          _statusMessage = e.toString();
        });
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _push() async {
    setState(() {
      _isBusy = true;
      _isPushing = true;
      _statusMessage = null;
    });
    try {
      final output = await widget.store.pushChanges();
      if (mounted) {
        if (output == null) {
          setState(() {
            _isError = true;
            _statusMessage = 'Connect to Host and select a project first.';
          });
        } else {
          final firstLine = output
              .split('\n')
              .map((l) => l.trim())
              .where((l) => l.isNotEmpty)
              .lastOrNull;
          setState(() {
            _isError = false;
            _statusMessage = firstLine ?? 'Pushed';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isError = true;
          _statusMessage = e.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _isPushing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final stagedCount = widget.store.stagedFilePaths.value.length;

        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Theme.of(context).dividerColor),
            ),
            color: Theme.of(context).colorScheme.surfaceContainerLow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Commit ($stagedCount staged)',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (stagedCount > 0)
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: _isBusy
                          ? null
                          : () => widget.store.unstageFiles(const []),
                      child: const Text(
                        'Unstage All',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _controller,
                minLines: 4,
                maxLines: 8,
                style: const TextStyle(fontSize: 12),
                decoration: const InputDecoration(
                  hintText: 'Commit message...',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.all(8),
                ),
                onChanged: (v) => widget.store.commitDraftMessage.value = v,
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 4),
                Text(
                  _statusMessage!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: _isError
                        ? Theme.of(context).colorScheme.error
                        : context.cfColors.added,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  FilledButton.icon(
                    onPressed: _isBusy || stagedCount == 0
                        ? null
                        : () => _commit(stageAllFirst: false),
                    icon: const Icon(Icons.check, size: 15),
                    label: const Text('Commit', style: TextStyle(fontSize: 12)),
                  ),
                  OutlinedButton(
                    onPressed: _isBusy
                        ? null
                        : () => _commit(stageAllFirst: true),
                    child: const Text(
                      'Stage All & Commit',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isBusy ? null : _push,
                    icon: const Icon(Icons.cloud_upload_outlined, size: 15),
                    label: Text(
                      _isPushing ? 'Pushing...' : 'Push',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
