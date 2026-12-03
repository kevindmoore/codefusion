import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/presentation/mobile_workspace.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

void main() {
  testWidgets('MobileWorkspace switches primary and More sheet panels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final activePanel = signal<String>('conversation');
    final registry = {
      'projects': WorkspacePanelDescriptor(
        id: 'projects',
        title: 'Projects',
        icon: Icons.folder_outlined,
        builder: (_) => const Center(child: Text('Projects View')),
      ),
      'conversation': WorkspacePanelDescriptor(
        id: 'conversation',
        title: 'AI Conversation',
        icon: Icons.chat_outlined,
        builder: (_) => const Center(child: Text('Conversation View')),
      ),
      'changes': WorkspacePanelDescriptor(
        id: 'changes',
        title: 'Changed Files',
        icon: Icons.difference_outlined,
        builder: (_) => const Center(child: Text('Changes View')),
      ),
      'diff': WorkspacePanelDescriptor(
        id: 'diff',
        title: 'Diff Viewer',
        icon: Icons.compare_arrows,
        builder: (_) => const Center(child: Text('Diff View')),
      ),
      'logs': WorkspacePanelDescriptor(
        id: 'logs',
        title: 'Runner Logs',
        icon: Icons.terminal,
        builder: (_) => const Center(child: Text('Logs View')),
      ),
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: MobileWorkspace(activePanelId: activePanel, registry: registry),
        ),
      ),
    );

    expect(find.text('Conversation View'), findsOneWidget);

    await tester.tap(find.text('Projects'));
    await tester.pump();
    expect(find.text('Projects View'), findsOneWidget);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Runner Logs'));
    await tester.pumpAndSettle();
    expect(find.text('Logs View'), findsOneWidget);
  });
}
