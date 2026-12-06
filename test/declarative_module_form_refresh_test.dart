import 'dart:async';

import 'package:codefusion/features/runners/declarative_module_form.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _flutter = DevelopmentModuleDefinition(
  id: 'flutter',
  name: 'Flutter',
  description: 'Run Flutter apps.',
  supportedActions: ['run'],
  fields: [
    ModuleFieldSchema(
      key: 'targetDevice',
      label: 'Target Device ID',
      type: ModuleFieldType.text,
      defaultValue: 'macos',
    ),
  ],
);

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('a refresh button next to the devices reloads them', (
    tester,
  ) async {
    var devices = <TargetDeviceInfo>[];
    late StateSetter rebuild;
    final refresh = Completer<void>();
    var refreshes = 0;

    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return DeclarativeModuleForm(
              module: _flutter,
              devices: devices,
              onSave: (_, _) {},
              onRefreshDevices: () {
                refreshes++;
                return refresh.future;
              },
            );
          },
        ),
      ),
    );

    expect(find.byTooltip('Refresh devices'), findsOneWidget);
    await tester.tap(find.byTooltip('Refresh devices'));
    await tester.pump();
    expect(refreshes, 1);
    // While it loads the button is replaced by a spinner.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byTooltip('Refresh devices'), findsNothing);

    rebuild(() {
      devices = const [
        TargetDeviceInfo(
          id: 'ios-1',
          name: 'iPhone 13 mini',
          targetPlatform: 'ios',
          isEmulator: false,
        ),
      ];
    });
    refresh.complete();
    await tester.pumpAndSettle();

    expect(find.byTooltip('Refresh devices'), findsOneWidget);
    // The new device is now in the dropdown's list.
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.textContaining('iPhone 13 mini'), findsOneWidget);
  });

  testWidgets('no refresh button when the form has no refresh callback', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(DeclarativeModuleForm(module: _flutter, onSave: (_, _) {})),
    );
    expect(find.byTooltip('Refresh devices'), findsNothing);
  });
}
