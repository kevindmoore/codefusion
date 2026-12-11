import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/services/demo/demo_mode.dart';
import 'package:material_ui/material_ui.dart';

/// Shown across the top of the phone app in demo mode: says the workspace
/// is a sample and offers the way out to pairing.
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        child: Row(
          children: [
            Icon(
              Icons.science_outlined,
              size: 18,
              color: scheme.onPrimaryContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Demo: sample project, no ${PlatformInfo.computer} connected.',
                style: TextStyle(
                  fontSize: 13,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            TextButton(
              key: const ValueKey('leave-demo'),
              onPressed: leaveDemo,
              child: const Text('Leave demo'),
            ),
          ],
        ),
      ),
    );
  }
}
