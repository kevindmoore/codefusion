part of 'dock_node.dart';

class DockSplit extends DockNode {
  const DockSplit({
    required this.axis,
    required this.weights,
    required this.children,
  });

  final Axis axis;
  final List<double> weights;
  final List<DockNode> children;

  @override
  Map<String, Object?> toJson() => {
    'type': 'split',
    'axis': axis == Axis.vertical ? 'vertical' : 'horizontal',
    'weights': weights,
    'children': children.map((c) => c.toJson()).toList(),
  };
}
