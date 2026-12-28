import 'package:codefusion/features/workspace/dock_node.dart';
import 'package:material_ui/material_ui.dart' show Axis;

/// Projects on the left, the conversation in the middle with the Terminal
/// showing under it, changes on the right. Memory and Diagnostics open
/// from the side bar when wanted; Settings opens in its own window.
const DockNode defaultDesktopLayout = DockSplit(
  axis: Axis.horizontal,
  weights: [0.20, 0.52, 0.28],
  children: [
    DockTabs(panelIds: ['projects']),
    DockSplit(
      axis: Axis.vertical,
      weights: [0.68, 0.32],
      children: [
        DockTabs(panelIds: ['conversation', 'diff', 'files']),
        DockTabs(panelIds: ['terminal', 'runners', 'logs']),
      ],
    ),
    DockTabs(panelIds: ['changes', 'history']),
  ],
);

/// The two-column layout for a narrow window.
const DockNode defaultTabletLayout = DockSplit(
  axis: Axis.horizontal,
  weights: [0.62, 0.38],
  children: [
    DockSplit(
      axis: Axis.vertical,
      weights: [0.70, 0.30],
      children: [
        DockTabs(panelIds: ['conversation', 'diff', 'files']),
        DockTabs(panelIds: ['terminal', 'runners', 'logs']),
      ],
    ),
    DockTabs(panelIds: ['projects', 'changes', 'history']),
  ],
);
