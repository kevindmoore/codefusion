import 'package:material_ui/material_ui.dart';

/// An in-window menu bar built from the same [PlatformMenuItem] definitions
/// that macOS shows in its system menu bar, so each menu is written once.
///
/// Used on Windows, which has no app menu bar of its own. A `&` in a label
/// marks its Alt accelerator (`&File` opens with Alt+F). Shortcuts are only
/// shown here; bind them with `AppShortcuts.bindingsFor`.
class WindowMenuBar extends StatelessWidget {
  const WindowMenuBar({super.key, required this.menus});

  final List<PlatformMenuItem> menus;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: MenuBar(
              style: const MenuStyle(
                elevation: WidgetStatePropertyAll(0),
                backgroundColor: WidgetStatePropertyAll(Colors.transparent),
                padding: WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 4),
                ),
              ),
              children: menuWidgetsFor(menus),
            ),
          ),
        ],
      ),
    );
  }

  /// [items] as Material menu widgets: menus become submenus, groups are
  /// separated by dividers, and macOS-only items are left out.
  @visibleForTesting
  static List<Widget> menuWidgetsFor(List<PlatformMenuItem> items) {
    final widgets = <Widget>[];
    for (final item in items) {
      if (item is PlatformMenuItemGroup) {
        final members = menuWidgetsFor(item.members);
        if (members.isEmpty) continue;
        if (widgets.isNotEmpty && widgets.last is! Divider) {
          widgets.add(const Divider(height: 1));
        }
        widgets
          ..addAll(members)
          ..add(const Divider(height: 1));
      } else if (item is PlatformMenu) {
        widgets.add(
          SubmenuButton(
            menuChildren: menuWidgetsFor(item.menus),
            child: MenuAcceleratorLabel(item.label),
          ),
        );
      } else if (item is PlatformProvidedMenuItem) {
        continue; // Only exists in the macOS menu bar.
      } else {
        widgets.add(
          MenuItemButton(
            shortcut: item.shortcut,
            onPressed: item.onSelected,
            child: MenuAcceleratorLabel(item.label),
          ),
        );
      }
    }
    while (widgets.isNotEmpty && widgets.last is Divider) {
      widgets.removeLast();
    }
    return widgets;
  }
}
