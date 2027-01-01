import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Project names stand out from the chats under them', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    final now = DateTime.now().toUtc();
    store.projects.value = [
      for (final name in ['Alpha', 'Beta'])
        Project(
          id: name,
          name: name,
          rootPath: '/tmp/$name',
          createdAt: now,
          updatedAt: now,
        ),
    ];
    store.conversationsByProject.value = {
      'Alpha': [
        Conversation(
          id: 'c1',
          projectId: 'Alpha',
          title: 'A chat',
          provider: ProviderKind.claudeCode,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 260, child: ProjectsPanel(store: store)),
        ),
      ),
    );

    TextStyle styleOf(String text) => tester
        .widget<RichText>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        )
        .text
        .style!;

    final project = styleOf('Alpha');
    final chat = styleOf('A chat');
    expect(project.fontSize, greaterThanOrEqualTo(chat.fontSize! + 4));
    expect(project.fontWeight, FontWeight.w700);
    expect(chat.fontWeight, isNot(FontWeight.w700));
    // One line between the two projects, none above the first.
    expect(find.byType(Divider), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
