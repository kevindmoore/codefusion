import 'package:codefusion/features/workspace/docking_workspace.dart';

/// Pure edits on the dock layout tree. Each returns a new tree; nodes are
/// matched by identity, so pass the node instances from the current tree.

/// Returns [root] with [target] swapped for [replacement].
DockNode replaceDockNode(DockNode root, DockNode target, DockNode replacement) {
  if (identical(root, target)) return replacement;
  if (root is DockSplit) {
    return DockSplit(
      axis: root.axis,
      weights: root.weights,
      children: root.children
          .map((c) => replaceDockNode(c, target, replacement))
          .toList(),
    );
  }
  return root;
}

/// Moves [panelId] out of wherever it is and onto the end of [target]'s
/// tabs. Docks left empty are removed and their splits collapse.
DockNode? movePanelToDock(DockNode root, String panelId, DockTabs target) {
  DockNode? walk(DockNode current) {
    if (current is DockTabs) {
      if (identical(current, target)) {
        final nextIds = [...current.panelIds, panelId];
        return DockTabs(panelIds: nextIds, activeIndex: nextIds.length - 1);
      }
      final remaining = current.panelIds.where((id) => id != panelId).toList();
      if (remaining.isEmpty) return null;
      return DockTabs(
        panelIds: remaining,
        activeIndex: current.activeIndex.clamp(0, remaining.length - 1),
      );
    }
    if (current is DockSplit) return _rebuildSplit(current, walk);
    return current;
  }

  return walk(root);
}

/// True when [dock] sits inside a split, so it can merge into a neighbor.
bool canMergeDock(DockNode root, DockTabs dock) =>
    !identical(root, dock) && _parentOf(root, dock) != null;

/// Undoes a split: moves every tab of [dock] into the neighboring dock (the
/// one before it in its split, else the one after) and removes [dock], so
/// the panels go back where they were split from. The merged dock shows
/// the panel that was active in [dock].
DockNode mergeDockIntoNeighbor(DockNode root, DockTabs dock) {
  final parent = _parentOf(root, dock);
  if (parent == null) return root;
  final index = parent.children.indexWhere((c) => identical(c, dock));
  final before = index > 0;
  final sibling = parent.children[before ? index - 1 : index + 1];
  final target = before ? _lastLeaf(sibling) : _firstLeaf(sibling);

  final moved = dock.panelIds
      .where((id) => !target.panelIds.contains(id))
      .toList();
  final mergedIds = [...target.panelIds, ...moved];
  final activeId = dock.panelIds.isEmpty
      ? null
      : dock.panelIds[dock.activeIndex.clamp(0, dock.panelIds.length - 1)];
  final merged = DockTabs(
    panelIds: mergedIds,
    activeIndex: activeId == null
        ? target.activeIndex
        : mergedIds.indexOf(activeId),
  );

  DockNode? walk(DockNode current) {
    if (identical(current, dock)) return null;
    if (identical(current, target)) return merged;
    if (current is DockSplit) return _rebuildSplit(current, walk);
    return current;
  }

  return walk(root) ?? merged;
}

/// Rebuilds [split] with [walk] applied to each child, dropping removed
/// children with their weights and collapsing a one-child split.
DockNode? _rebuildSplit(DockSplit split, DockNode? Function(DockNode) walk) {
  final children = <DockNode>[];
  final weights = <double>[];
  for (var i = 0; i < split.children.length; i++) {
    final child = walk(split.children[i]);
    if (child == null) continue;
    children.add(child);
    weights.add(i < split.weights.length ? split.weights[i] : 1.0);
  }
  if (children.isEmpty) return null;
  if (children.length == 1) return children.first;
  return DockSplit(axis: split.axis, weights: weights, children: children);
}

/// Returns [root] with every panel in [minimized] hidden, collapsing any
/// empty docks or single-child splits while keeping the underlying layout
/// intact for when panels are restored. Returns `null` if every panel is
/// minimized.
DockNode? visibleDockLayout(DockNode root, Set<String> minimized) {
  if (minimized.isEmpty) return root;
  DockNode? walk(DockNode node) {
    switch (node) {
      case DockTabs(:final panelIds, :final activeIndex):
        final visible = panelIds
            .where((id) => !minimized.contains(id))
            .toList();
        if (visible.isEmpty) return null;
        final activeId = panelIds.isEmpty
            ? null
            : panelIds[activeIndex.clamp(0, panelIds.length - 1)];
        final nextIdx = activeId != null ? visible.indexOf(activeId) : -1;
        return DockTabs(
          panelIds: visible,
          activeIndex: nextIdx >= 0
              ? nextIdx
              : activeIndex.clamp(0, visible.length - 1),
        );
      case DockSplit():
        return _rebuildSplit(node, walk);
    }
  }

  return walk(root);
}

DockSplit? _parentOf(DockNode current, DockNode child) {
  if (current is! DockSplit) return null;
  for (final c in current.children) {
    if (identical(c, child)) return current;
    final found = _parentOf(c, child);
    if (found != null) return found;
  }
  return null;
}

DockTabs _firstLeaf(DockNode node) =>
    node is DockSplit ? _firstLeaf(node.children.first) : node as DockTabs;

DockTabs _lastLeaf(DockNode node) =>
    node is DockSplit ? _lastLeaf(node.children.last) : node as DockTabs;

/// Returns [root] with [panelId] in front of its dock, added to the last
/// dock when it is in none. Returns [root] itself when nothing changes.
DockNode showPanel(DockNode root, String panelId) {
  DockNode walk(DockNode node) {
    switch (node) {
      case DockTabs(:final panelIds, :final activeIndex):
        final index = panelIds.indexOf(panelId);
        return index < 0 || index == activeIndex
            ? node
            : DockTabs(panelIds: panelIds, activeIndex: index);
      case DockSplit(:final axis, :final weights, :final children):
        final next = children.map(walk).toList();
        for (var i = 0; i < next.length; i++) {
          if (!identical(next[i], children[i])) {
            return DockSplit(axis: axis, weights: weights, children: next);
          }
        }
        return node;
    }
  }

  if (_containsPanel(root, panelId)) return walk(root);
  final last = _lastLeaf(root);
  return replaceDockNode(
    root,
    last,
    DockTabs(
      panelIds: [...last.panelIds, panelId],
      activeIndex: last.panelIds.length,
    ),
  );
}

/// Returns [root] with the first tab of every dock in front.
DockNode withFirstTabs(DockNode root) => switch (root) {
  DockTabs(:final panelIds) => DockTabs(panelIds: panelIds),
  DockSplit(:final axis, :final weights, :final children) => DockSplit(
    axis: axis,
    weights: weights,
    children: children.map(withFirstTabs).toList(),
  ),
};

bool _containsPanel(DockNode node, String panelId) => switch (node) {
  DockTabs(:final panelIds) => panelIds.contains(panelId),
  DockSplit(:final children) => children.any((c) => _containsPanel(c, panelId)),
};
