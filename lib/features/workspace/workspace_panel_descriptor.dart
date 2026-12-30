import 'package:material_ui/material_ui.dart';

class WorkspacePanelDescriptor {
  const WorkspacePanelDescriptor({
    required this.id,
    required this.title,
    required this.icon,
    required this.builder,
    String? label,
    this.minHeight,
  }) : label = label ?? title;

  /// The smallest height the dock lays the panel out at; a shorter split
  /// scrolls it. Null uses the dock's default.
  final double? minHeight;

  final String id;
  final String title;

  /// The short name under the icon in the side bar.
  final String label;
  final IconData icon;
  final WidgetBuilder builder;
}
