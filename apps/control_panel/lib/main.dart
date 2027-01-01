import 'package:codefusion_control/control_script.dart';
import 'package:codefusion_control/dart_control_runner.dart';
import 'package:codefusion_control/hot_restart_button.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final checkout = findCheckout();
  runApp(
    ControlPanelApp(
      controller: checkout == null
          ? null
          : (ControlPanelController(DartControlRunner(checkout).call)
              ..startPolling()),
    ),
  );
}

class ControlPanelApp extends StatelessWidget {
  const ControlPanelApp({super.key, required this.controller});

  /// Null when the CodeFusion checkout could not be found.
  final ControlPanelController? controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CodeFusion Control',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
      ),
      home: Scaffold(
        body: controller == null
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Could not find the CodeFusion folder. Open this app from '
                    'apps/control_panel inside it, or set CODEFUSION_ROOT.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ControlPanel(controller: controller!),
      ),
    );
  }
}

class ControlPanel extends StatelessWidget {
  const ControlPanel({super.key, required this.controller});

  final ControlPanelController controller;

  /// Stopping or restarting the Host ends any agent that is working, so ask first.
  Future<void> _confirmThen(
    BuildContext context,
    ControlAction action,
    String what,
  ) async {
    if (controller.serverUp != true) return controller.run(action);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(what),
        content: const Text(
          'Any agent that is working right now will be stopped.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(what),
          ),
        ],
      ),
    );
    if (ok == true) await controller.run(action);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final busy = controller.busy;
        final serverUp = controller.serverUp;
        final appUp = controller.appUp;
        final appStarting = controller.appStarting;
        final statusKnown = serverUp != null || appUp != null;
        final canStartAll =
            busy == null &&
            statusKnown &&
            !(serverUp == true && (appUp == true || appStarting));
        final canRestartAll =
            busy == null && !appStarting && (serverUp == true || appUp == true);
        final canStopAll = busy == null && (serverUp == true || appUp == true);
        final globalStyle = OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(40),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        );

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ServiceCard(
                title: 'Server (Host)',
                icon: Icons.dns_outlined,
                up: serverUp,
                busy: busy,
                startAction: ControlAction.serverStart,
                restartAction: ControlAction.serverRestart,
                stopAction: ControlAction.serverStop,
                startTooltip: 'Start the Host server',
                restartTooltip: 'Restart the Host (picks up Host code changes)',
                stopTooltip: 'Stop the Host server',
                onStart: () => controller.run(ControlAction.serverStart),
                onRestart: () => _confirmThen(
                  context,
                  ControlAction.serverRestart,
                  'Restart Server',
                ),
                onStop: () => _confirmThen(
                  context,
                  ControlAction.serverStop,
                  'Stop Server',
                ),
              ),
              const SizedBox(height: 12),
              _ServiceCard(
                title: 'Desktop App',
                titleAction: HotRestartButton(controller: controller),
                icon: Icons.desktop_mac_outlined,
                up: appUp,
                starting: appStarting,
                busy: busy,
                startAction: ControlAction.appStart,
                restartAction: ControlAction.appRestart,
                stopAction: ControlAction.appStop,
                startTooltip: 'Start the desktop app',
                restartTooltip: 'Restart the desktop app (rebuilds it)',
                stopTooltip: 'Stop the desktop app',
                onStart: () => controller.run(ControlAction.appStart),
                onRestart: () => controller.run(ControlAction.appRestart),
                onStop: () => controller.run(ControlAction.appStop),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Tooltip(
                      message: 'Start both the Host and the desktop app',
                      child: OutlinedButton.icon(
                        key: ValueKey('action-${ControlAction.startAll.name}'),
                        style: globalStyle,
                        onPressed: canStartAll
                            ? () => controller.run(ControlAction.startAll)
                            : null,
                        icon: busy == ControlAction.startAll
                            ? const _ButtonSpinner()
                            : const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Start All'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Tooltip(
                      message:
                          'Stop both, then start the Host and the desktop app',
                      child: OutlinedButton.icon(
                        key: ValueKey(
                          'action-${ControlAction.restartAll.name}',
                        ),
                        style: globalStyle,
                        onPressed: canRestartAll
                            ? () => _confirmThen(
                                context,
                                ControlAction.restartAll,
                                'Restart All',
                              )
                            : null,
                        icon: busy == ControlAction.restartAll
                            ? const _ButtonSpinner()
                            : const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Restart All'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Tooltip(
                      message: 'Stop both the desktop app and the Host',
                      child: OutlinedButton.icon(
                        key: ValueKey('action-${ControlAction.stopAll.name}'),
                        style: globalStyle,
                        onPressed: canStopAll
                            ? () => _confirmThen(
                                context,
                                ControlAction.stopAll,
                                'Stop All',
                              )
                            : null,
                        icon: busy == ControlAction.stopAll
                            ? const _ButtonSpinner()
                            : const Icon(Icons.stop_rounded, size: 18),
                        label: const Text('Stop All'),
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                controller.message,
                key: const ValueKey('message'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: controller.failed
                      ? scheme.error
                      : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.title,
    this.titleAction,
    required this.icon,
    required this.up,
    this.starting = false,
    required this.busy,
    required this.startAction,
    required this.restartAction,
    required this.stopAction,
    required this.startTooltip,
    required this.restartTooltip,
    required this.stopTooltip,
    required this.onStart,
    required this.onRestart,
    required this.onStop,
  });

  final String title;

  /// Shown between the title and the status badge.
  final Widget? titleAction;
  final IconData icon;
  final bool? up;
  final bool starting;
  final ControlAction? busy;
  final ControlAction startAction;
  final ControlAction restartAction;
  final ControlAction stopAction;
  final String startTooltip;
  final String restartTooltip;
  final String stopTooltip;
  final VoidCallback onStart;
  final VoidCallback onRestart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canStart = busy == null && !starting && up == false;
    final canRestartOrStop = busy == null && !starting && up == true;
    final compactStyle = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(40),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ?titleAction,
              const SizedBox(width: 8),
              _StatusBadge(up: up, starting: starting),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Tooltip(
                  message: startTooltip,
                  child: FilledButton.icon(
                    key: ValueKey('action-${startAction.name}'),
                    style: compactStyle,
                    onPressed: canStart ? onStart : null,
                    icon: busy == startAction
                        ? const _ButtonSpinner()
                        : const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Start'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Tooltip(
                  message: restartTooltip,
                  child: FilledButton.tonalIcon(
                    key: ValueKey('action-${restartAction.name}'),
                    style: compactStyle,
                    onPressed: canRestartOrStop ? onRestart : null,
                    icon: busy == restartAction
                        ? const _ButtonSpinner()
                        : const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Restart'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Tooltip(
                  message: stopTooltip,
                  child: FilledButton.tonalIcon(
                    key: ValueKey('action-${stopAction.name}'),
                    style: compactStyle.copyWith(
                      backgroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.disabled)
                            ? null
                            : scheme.errorContainer,
                      ),
                      foregroundColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.disabled)
                            ? null
                            : scheme.onErrorContainer,
                      ),
                    ),
                    onPressed: canRestartOrStop ? onStop : null,
                    icon: busy == stopAction
                        ? const _ButtonSpinner()
                        : const Icon(Icons.stop_rounded, size: 18),
                    label: const Text('Stop'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.up, this.starting = false});

  final bool? up;
  final bool starting;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (dotColor, textColor, bgColor, text) = starting
        ? (
            scheme.primary,
            scheme.primary,
            scheme.primary.withValues(alpha: 0.14),
            'Starting…',
          )
        : switch (up) {
            true => (
              Colors.green,
              Colors.green.shade300,
              Colors.green.withValues(alpha: 0.14),
              'Running',
            ),
            false => (
              scheme.outline,
              scheme.onSurfaceVariant,
              scheme.surfaceContainerHighest,
              'Stopped',
            ),
            null => (
              scheme.outline,
              scheme.onSurfaceVariant,
              scheme.surfaceContainerHighest,
              'Checking…',
            ),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 8, color: dotColor),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 14,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}
