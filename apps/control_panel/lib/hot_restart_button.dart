import 'package:codefusion_control/control_script.dart';
import 'package:material_ui/material_ui.dart';

/// Hot Restart, in the title row of the Desktop App card. Nothing where hot
/// restart isn't supported.
class HotRestartButton extends StatelessWidget {
  const HotRestartButton({super.key, required this.controller});

  final ControlPanelController controller;

  @override
  Widget build(BuildContext context) {
    final ready = controller.canHotRestart;
    if (ready == null) return const SizedBox.shrink();
    const action = ControlAction.appHotRestart;
    return Tooltip(
      message: ready || controller.appUp != true
          ? 'Load Dart changes without rebuilding the app'
          : 'Not ready. If the app was not started from this panel, '
                'use Restart once.',
      child: TextButton.icon(
        key: ValueKey('action-${action.name}'),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 24),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.standard,
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
        onPressed: ready && controller.busy == null
            ? () => controller.run(action)
            : null,
        icon: controller.busy == action
            ? const SizedBox.square(
                dimension: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.bolt_rounded, size: 16),
        label: const Text('Hot Restart'),
      ),
    );
  }
}
