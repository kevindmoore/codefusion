import 'dart:async';

import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/services/update_checker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// App bar button shown only while a newer CodeFusion is published. It
/// opens the release page; the download and install are the user's.
class UpdateAvailableButton extends StatelessWidget {
  const UpdateAvailableButton({super.key, required this.checker});

  final UpdateChecker checker;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final update = checker.available.value;
        if (update == null) return const SizedBox.shrink();
        return IconButton(
          key: const ValueKey('update-available'),
          tooltip:
              'CodeFusion ${update.version} is available. Click to '
              'open the download page.',
          icon: Icon(Icons.system_update_alt, color: context.cfColors.added),
          onPressed: () => unawaited(checker.openDownload()),
        );
      },
    );
  }
}
