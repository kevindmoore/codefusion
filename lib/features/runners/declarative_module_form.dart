import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

class DeclarativeModuleForm extends StatefulWidget {
  const DeclarativeModuleForm({
    super.key,
    required this.module,
    required this.onSave,
    this.onCancel,
    this.devices = const [],
    this.initialName,
    this.initialValues = const {},
  });

  final DevelopmentModuleDefinition module;
  final void Function(String name, Map<String, String> values) onSave;
  final VoidCallback? onCancel;
  final List<TargetDeviceInfo> devices;
  final String? initialName;
  final Map<String, String> initialValues;

  @override
  State<DeclarativeModuleForm> createState() => _DeclarativeModuleFormState();
}

class _DeclarativeModuleFormState extends State<DeclarativeModuleForm> {
  late final TextEditingController _nameController;
  final Map<String, String> _values = {};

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
              FilledButton(
                onPressed: () =>
                    widget.onSave(_nameController.text.trim(), _values),
                child: const Text('Save Runner'),
              ),
            ],
          ),
        ],
      ),
    );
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
      return DropdownButtonFormField<String>(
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
      case ModuleFieldType.text:
      case ModuleFieldType.number:
      case ModuleFieldType.filePath:
      case ModuleFieldType.directoryPath:
      case ModuleFieldType.argumentList:
        return TextFormField(
          initialValue: _values[field.key] ?? '',
          decoration: InputDecoration(
            labelText: field.label,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          keyboardType: field.type == ModuleFieldType.number
              ? TextInputType.number
              : TextInputType.text,
          onChanged: (v) => _values[field.key] = v,
        );
    }
  }
}
