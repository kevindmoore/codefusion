import 'dart:async';

import 'package:codefusion/services/update_checker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Settings row: the installed version, whether a newer one is published,
/// and buttons to check again or open the download page.
class UpdateSetting extends StatefulWidget {
  const UpdateSetting({super.key, required this.checker});

  final UpdateChecker checker;

  @override
  State<UpdateSetting> createState() => _UpdateSettingState();
}

class _UpdateSettingState extends State<UpdateSetting> {
  @override
  void initState() {
    super.initState();
    // Opening Settings is a good moment to look, unless it already did.
    if (widget.checker.state.value == UpdateCheckState.idle) {
      unawaited(widget.checker.check());
    }
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final checker = widget.checker;
        final state = checker.state.value;
        final installed = checker.installed.value;
        final update = checker.available.value;
        final status = switch (state) {
          UpdateCheckState.idle || UpdateCheckState.checking => 'Checking…',
          UpdateCheckState.upToDate => 'You have the latest version.',
          UpdateCheckState.available =>
            'Version ${update?.version} is available.',
          UpdateCheckState.failed => "Couldn't check for updates.",
        };
        return ListTile(
          key: const ValueKey('settings-updates'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.system_update_alt, size: 18),
          title: Text(
            installed == null ? 'Updates' : 'Updates · version $installed',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          subtitle: Text(status, style: const TextStyle(fontSize: 11)),
          trailing: update != null
              ? FilledButton.tonal(
                  onPressed: () => unawaited(checker.openDownload()),
                  child: const Text('Download'),
                )
              : OutlinedButton(
                  onPressed: state == UpdateCheckState.checking
                      ? null
                      : () => unawaited(checker.check()),
                  child: const Text('Check now'),
                ),
        );
      },
    );
  }
}
