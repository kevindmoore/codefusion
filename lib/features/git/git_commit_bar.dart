import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/git/commit_box_height.dart';
import 'package:codefusion/features/git/commit_resize_handle.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// The commit message box with its buttons. Give it a bounded height and
/// the box shrinks to fit; it never pushes the buttons out of view.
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
  bool _isWriting = false;

  static const _minBoxHeight = 48.0;

  final _boxKey = GlobalKey();

  /// The dragged height of the message box; null sizes it to the message.
  double? _boxHeight;

  @override
  void initState() {
    super.initState();
    CommitBoxHeight.load().then((saved) {
      if (mounted && saved != null && _boxHeight == null) {
        setState(() => _boxHeight = saved);
      }
    });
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

  /// Starts from the height on screen: the wanted one may not have fit.
  void _syncBoxHeight() {
    final shown = _boxKey.currentContext?.size?.height;
    if (shown != null) setState(() => _boxHeight = shown);
  }

  void _dragBox(double down) {
    final height = _boxHeight;
    if (height == null) return;
    setState(
      () => _boxHeight = (height - down).clamp(_minBoxHeight, 2000).toDouble(),
    );
  }

  void _endDrag() {
    if (_boxHeight == null) return;
    // After the last drag step is laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _boxHeight == null) return;
      _syncBoxHeight();
      CommitBoxHeight.save(_boxHeight);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _resetBox() {
    setState(() => _boxHeight = null);
    CommitBoxHeight.save(null);
  }

  Future<void> _writeWithAi() async {
    setState(() {
      _isBusy = true;
      _isWriting = true;
      _statusMessage = null;
    });
    String? error;
    try {
      await widget.store.suggestCommitMessage();
    } catch (e) {
      error = '$e'.replaceFirst('Bad state: ', '');
      if (error.contains('Unknown method')) {
        error = 'Restart the Host to use this.';
      }
    }
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _isWriting = false;
      _isError = error != null;
      _statusMessage = error;
    });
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
        final hasChanges =
            stagedCount > 0 || widget.store.changedFiles.value.isNotEmpty;
        final sized = _boxHeight != null;

        return Container(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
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
              CommitResizeHandle(
                onStart: _syncBoxHeight,
                onDrag: _dragBox,
                onEnd: _endDrag,
                onReset: _resetBox,
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Commit ($stagedCount staged)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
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
                  Tooltip(
                    message: stagedCount > 0
                        ? 'Have AI describe the staged changes'
                        : 'Have AI describe all the changes',
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: _isBusy || !hasChanges ? null : _writeWithAi,
                      icon: _isWriting
                          ? const SizedBox.square(
                              dimension: 13,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_awesome, size: 14),
                      label: Text(
                        _isWriting ? 'Writing...' : 'AI Message',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Flexible(
                child: SizedBox(
                  key: _boxKey,
                  height: _boxHeight,
                  child: TextField(
                    controller: _controller,
                    expands: sized,
                    minLines: sized ? null : 4,
                    maxLines: sized ? null : 8,
                    textAlignVertical: TextAlignVertical.top,
                    style: const TextStyle(fontSize: 12),
                    decoration: const InputDecoration(
                      hintText: 'Commit message...',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.all(8),
                    ),
                    onChanged: (v) => widget.store.commitDraftMessage.value = v,
                  ),
                ),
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
