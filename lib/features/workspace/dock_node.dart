import 'package:material_ui/material_ui.dart';

part 'dock_split.dart';
part 'dock_tabs.dart';

/// A docked layout: a group of tabbed panels, or a split of more nodes.
sealed class DockNode {
  const DockNode();

  Map<String, Object?> toJson();

  factory DockNode.fromJson(Map<String, Object?> json) {
    final type = json['type'] as String;
    if (type == 'tabs') {
      return DockTabs(
        panelIds: (json['panelIds'] as List).cast<String>(),
        activeIndex: (json['activeIndex'] as int?) ?? 0,
      );
    }
    return DockSplit(
      axis: json['axis'] == 'vertical' ? Axis.vertical : Axis.horizontal,
      weights: (json['weights'] as List)
          .map((e) => (e as num).toDouble())
          .toList(),
      children: (json['children'] as List)
          .map((e) => DockNode.fromJson((e as Map).cast<String, Object?>()))
          .toList(),
    );
  }
}
