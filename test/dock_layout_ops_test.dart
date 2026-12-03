import 'package:codefusion/features/workspace/dock_layout_ops.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

List<String> _ids(DockNode n) => switch (n) {
  DockTabs(:final panelIds) => panelIds,
  DockSplit(:final children) => [for (final c in children) ..._ids(c)],
};

void main() {
  test('split then unsplit puts the panel back in its dock', () {
    const original = DockTabs(
      panelIds: ['projects', 'conversation'],
      activeIndex: 1,
    );
    // What "Split Right" on the AI Conversation tab produces.
    const left = DockTabs(panelIds: ['projects'], activeIndex: 0);
    const right = DockTabs(panelIds: ['conversation'], activeIndex: 0);
    const split = DockSplit(
      axis: Axis.horizontal,
      weights: [0.5, 0.5],
      children: [left, right],
    );

    expect(canMergeDock(split, right), isTrue);
    expect(canMergeDock(original, original), isFalse);

    final merged = mergeDockIntoNeighbor(split, right) as DockTabs;
    expect(merged.panelIds, original.panelIds);
    expect(merged.panelIds[merged.activeIndex], 'conversation');
  });

  test('unsplit inside a larger layout keeps the other panels', () {
    const c = DockTabs(panelIds: ['conversation'], activeIndex: 0);
    const root = DockSplit(
      axis: Axis.horizontal,
      weights: [0.3, 0.7],
      children: [
        DockTabs(panelIds: ['projects'], activeIndex: 0),
        DockSplit(
          axis: Axis.vertical,
          weights: [0.5, 0.5],
          children: [
            DockTabs(panelIds: ['changes', 'diff'], activeIndex: 0),
            c,
          ],
        ),
      ],
    );

    final merged = mergeDockIntoNeighbor(root, c) as DockSplit;
    expect(merged.children, hasLength(2));
    expect(merged.weights, [0.3, 0.7]);
    expect(_ids(merged), ['projects', 'changes', 'diff', 'conversation']);
  });

  test('first child merges into the dock after it', () {
    const a = DockTabs(panelIds: ['logs'], activeIndex: 0);
    const root = DockSplit(
      axis: Axis.vertical,
      weights: [0.5, 0.5],
      children: [
        a,
        DockTabs(panelIds: ['runners'], activeIndex: 0),
      ],
    );
    final merged = mergeDockIntoNeighbor(root, a) as DockTabs;
    expect(merged.panelIds, ['runners', 'logs']);
    expect(merged.panelIds[merged.activeIndex], 'logs');
  });
}
