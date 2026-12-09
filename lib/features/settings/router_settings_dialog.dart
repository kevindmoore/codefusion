import 'dart:async';

import 'package:codefusion/features/conversation/auto_router_status.dart';
import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/local_model_section.dart';
import 'package:codefusion/features/settings/router_backend_choice.dart';
import 'package:codefusion/features/settings/routing_table_dialog.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Chooses how Auto classifies turns: Claude Haiku on the user's Claude
/// plan (default), or their own OpenAI-compatible server (LM Studio,
/// Ollama `/v1`, llama.cpp, ...). CodeFusion assumes no server.
Future<void> showRouterSettingsDialog(
  BuildContext context,
  WorkspaceStore store,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _RouterSettingsDialog(store: store),
  );
}

class _RouterSettingsDialog extends StatefulWidget {
  const _RouterSettingsDialog({required this.store});

  final WorkspaceStore store;

  @override
  State<_RouterSettingsDialog> createState() => _RouterSettingsDialogState();
}

class _RouterSettingsDialogState extends State<_RouterSettingsDialog> {
  final _url = TextEditingController();
  final _model = TextEditingController();
  final _key = TextEditingController();
  final _timeout = TextEditingController();
  final _fableCap = TextEditingController();

  /// The saved config; fields this dialog doesn't show (the routing table)
  /// are carried through unchanged.
  RouterEndpointConfig _loaded = const RouterEndpointConfig();
  RouterBackend _backend = RouterBackend.claude;
  bool _noThinking = false;
  bool _allowFable = false;
  String _localModel = '';
  List<String> _localCells = RouterEndpointConfig.defaultLocalCells;
  bool _busy = true;
  List<String> _models = const [];
  String? _status;
  bool _statusOk = false;

  HostClient get _client => widget.store.client;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_url, _model, _key, _timeout, _fableCap]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final c = await _client.getRouterConfig();
      _loaded = c;
      _backend = c.backend;
      _fableCap.text = '${c.fableDailyCap}';
      _url.text = c.baseUrl;
      _model.text = c.model;
      _key.text = c.apiKey ?? '';
      _timeout.text = '${c.timeoutMs}';
      _noThinking = c.reasoningEffort == 'none';
      _allowFable = c.allowFable;
      _localModel = c.localModel;
      _localCells = c.localCells;
    } catch (e) {
      _setStatus('Could not load router settings: $e', ok: false);
    }
    if (mounted) setState(() => _busy = false);
  }

  RouterEndpointConfig _current() => _loaded.copyWith(
    backend: _backend,
    baseUrl: _url.text.trim(),
    model: _model.text.trim(),
    apiKey: _key.text.trim().isEmpty ? null : _key.text.trim(),
    reasoningEffort: _noThinking ? 'none' : null,
    timeoutMs:
        int.tryParse(_timeout.text.trim()) ??
        const RouterEndpointConfig().timeoutMs,
    allowFable: _allowFable,
    fableDailyCap:
        int.tryParse(_fableCap.text.trim()) ??
        const RouterEndpointConfig().fableDailyCap,
    localModel: _localModel,
    localCells: _localCells,
  );

  Future<void> _editTable() async {
    final table = await showRoutingTableDialog(
      context,
      _loaded.routingTable,
      allowFable: _allowFable,
      modelsByProvider: {
        for (final p in ProviderKind.values)
          p: widget.store.modelsByProvider.value[p] ?? p.fallbackModels,
      },
    );
    if (table == null) return;
    _loaded = _loaded.copyWith(routingTable: table);
    _setStatus('Routing table changed; Save to keep it', ok: true);
  }

  void _setStatus(String text, {required bool ok}) {
    if (!mounted) return;
    setState(() {
      _status = text;
      _statusOk = ok;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      _setStatus('$e', ok: false);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _fetchModels() => _run(() async {
    final res = await _client.listRouterModels(_current());
    if (res.error != null) return _setStatus(res.error!, ok: false);
    if (!mounted) return;
    setState(() => _models = res.models);
    _setStatus('${res.models.length} models found', ok: true);
  });

  Future<void> _test() => _run(() async {
    final r = await _client.testRouter(_current());
    _setStatus(
      r.ok
          ? 'Works: ${r.kind}, tier ${r.tier} in ${r.latencyMs} ms'
          : 'Failed: ${r.error}',
      ok: r.ok,
    );
  });

  Future<void> _save() => _run(() async {
    await _client.saveRouterConfig(_current());
    // The picker offers Auto only when the chosen router can run.
    unawaited(AutoRouterStatus.of(widget.store).refresh(force: true));
    if (mounted) Navigator.of(context).pop();
  });

  Widget _urlField(InputDecoration dense, {required String label}) => TextField(
    key: const ValueKey('router-server-url'),
    controller: _url,
    decoration: dense.copyWith(
      labelText: label,
      hintText: 'http://127.0.0.1:1234/v1',
      helperText: 'A server on another machine needs https',
    ),
  );

  /// The local router's server settings, shown only when it is chosen.
  List<Widget> _localRouterFields(InputDecoration dense) => [
    _urlField(dense, label: 'Server URL'),
    const SizedBox(height: 10),
    Row(
      children: [
        Expanded(
          child: _models.isEmpty
              ? TextField(
                  controller: _model,
                  decoration: dense.copyWith(labelText: 'Model id'),
                )
              : DropdownButtonFormField<String>(
                  initialValue: _models.contains(_model.text)
                      ? _model.text
                      : null,
                  isExpanded: true,
                  decoration: dense.copyWith(labelText: 'Model'),
                  items: [
                    for (final m in _models)
                      DropdownMenuItem(value: m, child: Text(m)),
                  ],
                  onChanged: (v) => _model.text = v ?? _model.text,
                ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: _busy ? null : _fetchModels,
          child: const Text('List models'),
        ),
      ],
    ),
    const SizedBox(height: 10),
    TextField(
      controller: _key,
      obscureText: true,
      decoration: dense.copyWith(labelText: 'API key (optional)'),
    ),
    const SizedBox(height: 10),
    TextField(
      controller: _timeout,
      keyboardType: TextInputType.number,
      decoration: dense.copyWith(labelText: 'Timeout (ms)'),
    ),
    SwitchListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: const Text('Turn off thinking'),
      subtitle: const Text(
        'Sends reasoning_effort "none". Needed for thinking models '
        'such as Gemma 4 31B.',
      ),
      value: _noThinking,
      onChanged: (v) => setState(() => _noThinking = v),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const dense = InputDecoration(border: OutlineInputBorder(), isDense: true);
    return AlertDialog(
      title: const Text('Router model (Auto mode)'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Auto asks a router model which model fits each request.',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              RouterBackendChoice(
                value: _backend,
                enabled: !_busy,
                onChanged: (b) => setState(() => _backend = b),
              ),
              const SizedBox(height: 8),
              if (_backend == RouterBackend.local) ...[
                ..._localRouterFields(dense),
                const SizedBox(height: 10),
              ],
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Allow Fable'),
                subtitle: const Text(
                  'Hardest design and debugging turns use Fable instead of '
                  'Opus. Uses your plan allowance fastest.',
                ),
                value: _allowFable,
                onChanged: (v) => setState(() => _allowFable = v),
              ),
              if (_allowFable) ...[
                TextField(
                  controller: _fableCap,
                  keyboardType: TextInputType.number,
                  decoration: dense.copyWith(
                    labelText: 'Fable turns per day (0 = no limit)',
                    helperText: 'After this many, Fable turns use Opus xhigh',
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _editTable,
                  icon: const Icon(Icons.table_chart_outlined, size: 16),
                  label: const Text('Edit routing table…'),
                ),
              ),
              const Divider(height: 24),
              // Local turns look their model up on the same server, so a
              // Claude-routed setup still needs its URL for them.
              if (_backend == RouterBackend.claude) ...[
                _urlField(
                  dense,
                  label: 'Local model server URL (only for local turns)',
                ),
                const SizedBox(height: 10),
              ],
              LocalModelSection(
                localModel: _localModel,
                localCells: _localCells,
                enabled: !_busy,
                findModels: () => _client.listLocalModels(_current()),
                onChanged: (model, cells) => setState(() {
                  _localModel = model;
                  _localCells = cells;
                }),
              ),
              const SizedBox(height: 10),
              if (_status != null)
                Text(
                  _status!,
                  style: TextStyle(
                    fontSize: 12,
                    color: _statusOk ? scheme.primary : scheme.error,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : _test,
          child: const Text('Test connection'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
