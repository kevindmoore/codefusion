part of 'dock_node.dart';

class DockTabs extends DockNode {
  const DockTabs({required this.panelIds, this.activeIndex = 0});

  final List<String> panelIds;
  final int activeIndex;

  @override
  Map<String, Object?> toJson() => {
    'type': 'tabs',
    'panelIds': panelIds,
    'activeIndex': activeIndex,
  };
}
