import 'dart:io';

import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

class DeclarativeModuleForm extends StatefulWidget {
  const DeclarativeModuleForm({
    super.key,
    required this.module,
    required this.onSave,
    this.onCancel,
    this.devices = const [],
    this.onRefreshDevices,
    this.initialName,
    this.initialValues = const {},
    this.projectRoot,
    this.pickFiles,
  });

  /// Picked files inside this folder are saved relative to it.
  final String? projectRoot;

  /// Replaces the system file dialog (tests).
  final Future<List<String>> Function({required bool multiple})? pickFiles;

  final DevelopmentModuleDefinition module;
  final void Function(String name, Map<String, String> values) onSave;
  final VoidCallback? onCancel;
  final List<TargetDeviceInfo> devices;

  /// Reloads [devices]; when set, a refresh button sits next to the device
  /// list so a missing device can be found without closing the dialog.
  final Future<void> Function()? onRefreshDevices;
  final String? initialName;
  final Map<String, String> initialValues;

  @override
  State<DeclarativeModuleForm> createState() => _DeclarativeModuleFormState();
}

class _DeclarativeModuleFormState extends State<DeclarativeModuleForm> {
  late final TextEditingController _nameController;
  final Map<String, String> _values = {};
  final Map<String, TextEditingController> _pathControllers = {};

  /// Keys of required fields that were empty at the last Save.
  Set<String> _missing = const {};
  bool _refreshingDevices = false;

  Future<void> _refreshDevices() async {
    setState(() => _refreshingDevices = true);
    try {
      await widget.onRefreshDevices!();
    } finally {
      if (mounted) setState(() => _refreshingDevices = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.initialName ?? '${widget.module.name} Runner',
    );
    for (final field in widget.module.fields) {
      if (field.defaultValue != null) {
        _values[field.key] = field.defaultValue!;
      }
    }
    _values.addAll(widget.initialValues);
  }

  @override
  void dispose() {
    _nameController.dispose();
    for (final c in _pathControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Runner Name',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          for (final field in widget.module.fields) ...[
            _buildField(field),
            const SizedBox(height: 10),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (widget.onCancel != null) ...[
                TextButton(
                  onPressed: widget.onCancel,
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
              ],
              FilledButton(onPressed: _save, child: const Text('Save Runner')),
            ],
          ),
        ],
      ),
    );
  }

  void _save() {
    final missing = RunnerConfigBuilder.missingRequired(widget.module, _values);
    setState(() => _missing = {for (final f in missing) f.key});
    if (missing.isEmpty) widget.onSave(_nameController.text.trim(), _values);
  }

  Widget _buildField(ModuleFieldSchema field) {
    if (field.key == 'targetDevice') {
      final current = _values[field.key];
      final options = <({String id, String label})>[
        for (final d in widget.devices)
          (id: d.id, label: '${d.name} (${d.id})'),
        if (current != null &&
            current.isNotEmpty &&
            !widget.devices.any((d) => d.id == current))
          (id: current, label: current),
        if (widget.devices.isEmpty && (current == null || current.isEmpty))
          const (id: 'macos', label: 'macOS (macos)'),
      ];
      final selected = (current != null && options.any((o) => o.id == current))
          ? current
          : options.first.id;
      _values[field.key] = selected;
      final dropdown = DropdownButtonFormField<String>(
        key: ValueKey('targetDevice:${options.length}:$selected'),
        initialValue: selected,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: field.label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          for (final opt in options)
            DropdownMenuItem(
              value: opt.id,
              child: Text(opt.label, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          if (v != null) setState(() => _values[field.key] = v);
        },
      );
      if (widget.onRefreshDevices == null) return dropdown;
      return Row(
        children: [
          Expanded(child: dropdown),
          const SizedBox(width: 4),
          _refreshingDevices
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  tooltip: 'Refresh devices',
                  icon: const Icon(Icons.refresh, size: 20),
                  onPressed: _refreshDevices,
                ),
        ],
      );
    }

    switch (field.type) {
      case ModuleFieldType.boolean:
        final current = _values[field.key] == 'true';
        return SwitchListTile(
          dense: true,
          title: Text(field.label),
          value: current,
          onChanged: (v) => setState(() => _values[field.key] = '$v'),
        );
      case ModuleFieldType.select:
        return DropdownButtonFormField<String>(
          initialValue:
              _values[field.key] ??
              (field.options.isNotEmpty ? field.options.first : null),
          decoration: InputDecoration(
            labelText: field.label,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          items: field.options
              .map((o) => DropdownMenuItem(value: o, child: Text(o)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => _values[field.key] = v);
          },
        );
      case ModuleFieldType.filePath:
        return _pathField(field);
      case ModuleFieldType.text:
      case ModuleFieldType.number:
      case ModuleFieldType.directoryPath:
      case ModuleFieldType.argumentList:
        return TextFormField(
          initialValue: _values[field.key] ?? '',
          decoration: InputDecoration(
            labelText: field.required ? '${field.label} *' : field.label,
            border: const OutlineInputBorder(),
            isDense: true,
            errorText: _missing.contains(field.key)
                ? '${field.label} is required'
                : null,
          ),
          keyboardType: field.type == ModuleFieldType.number
              ? TextInputType.number
              : TextInputType.text,
          onChanged: (v) {
            _values[field.key] = v;
            if (_missing.contains(field.key) && v.trim().isNotEmpty) {
              setState(() => _missing = {..._missing}..remove(field.key));
            }
          },
        );
    }
  }

  /// A path typed by hand or chosen with Browse. Define files can be several,
  /// so picking adds to the list; any other path is replaced.
  Widget _pathField(ModuleFieldSchema field) {
    final multiple = field.key == 'dartDefineFiles';
    final controller = _pathControllers.putIfAbsent(
      field.key,
      () => TextEditingController(text: _values[field.key] ?? ''),
    );
    Future<void> browse() async {
      final picked =
          await (widget.pickFiles?.call(multiple: multiple) ??
              _pickFiles(multiple: multiple));
      if (picked.isEmpty || !mounted) return;
      final paths = [for (final p in picked) _relative(p)];
      final text = multiple
          ? RunnerArgs.join([...RunnerArgs.split(controller.text), ...paths])
          : RunnerArgs.join([paths.first]);
      controller.text = text;
      _setValue(field.key, text);
    }

    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: field.required ? '${field.label} *' : field.label,
        border: const OutlineInputBorder(),
        isDense: true,
        errorText: _missing.contains(field.key)
            ? '${field.label} is required'
            : null,
        suffixIcon: IconButton(
          tooltip: multiple ? 'Add Files' : 'Browse',
          icon: const Icon(Icons.folder_open, size: 18),
          onPressed: browse,
        ),
      ),
      onChanged: (v) => _setValue(field.key, v),
    );
  }

  void _setValue(String key, String v) {
    _values[key] = v;
    if (_missing.contains(key) && v.trim().isNotEmpty) {
      setState(() => _missing = {..._missing}..remove(key));
    }
  }

  Future<List<String>> _pickFiles({required bool multiple}) async {
    final root = widget.projectRoot;
    if (multiple) {
      final files = await openFiles(initialDirectory: root);
      return [for (final f in files) f.path];
    }
    final file = await openFile(initialDirectory: root);
    return [?file?.path];
  }

  /// [path] relative to the project folder when it is inside it, since
  /// `flutter run` starts there; otherwise left absolute.
  String _relative(String path) {
    final root = widget.projectRoot;
    if (root == null || root.isEmpty) return path;
    final sep = Platform.pathSeparator;
    final prefix = root.endsWith(sep) ? root : '$root$sep';
    return path.startsWith(prefix) ? path.substring(prefix.length) : path;
  }
}
