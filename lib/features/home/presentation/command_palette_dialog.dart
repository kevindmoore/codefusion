import 'package:material_ui/material_ui.dart';

/// Shows a searchable list of [commands] (name, action); picking one closes
/// the dialog and runs it.
Future<void> showCommandPaletteDialog(
  BuildContext context,
  List<(String, VoidCallback)> commands,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      var query = '';
      return StatefulBuilder(
        builder: (ctx, setState) {
          final filtered = commands
              .where((c) => c.$1.toLowerCase().contains(query.toLowerCase()))
              .toList();
          return AlertDialog(
            title: const Text('Command Palette'),
            // Up to 300 tall, but shrinks (the list scrolls) when the
            // keyboard leaves the dialog less room.
            content: SizedBox(
              width: 420,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: Column(
                  children: [
                    TextField(
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: 'Type a command...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (v) => setState(() => query = v),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final cmd = filtered[i];
                          return ListTile(
                            dense: true,
                            title: Text(cmd.$1),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              cmd.$2();
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
