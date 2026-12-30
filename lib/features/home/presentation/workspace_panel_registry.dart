import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/diagnostics/diagnostics_panel.dart';
import 'package:codefusion/features/files/file_explorer_panel.dart';
import 'package:codefusion/features/files/open_in_files.dart';
import 'package:codefusion/features/git/changed_files_panel.dart';
import 'package:codefusion/features/git/git_history_panel.dart';
import 'package:codefusion/features/git/graphical_diff_viewer.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/memory/memory_panel.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:codefusion/features/runners/runner_logs_panel.dart';
import 'package:codefusion/features/runners/runner_panel.dart';
import 'package:codefusion/features/settings/settings_panel.dart';
import 'package:codefusion/features/terminals/terminal_panel.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:material_ui/material_ui.dart';

Map<String, WorkspacePanelDescriptor> buildWorkspacePanelRegistry({
  required WorkspaceStore store,
  required void Function(String panelId) focusPanel,
  VoidCallback? onOpenProject,
  VoidCallback? onReviewChanges,
}) {
  return {
    'projects': WorkspacePanelDescriptor(
      id: 'projects',
      title: 'Projects',
      icon: Icons.folder_outlined,
      builder: (_) => ProjectsPanel(
        store: store,
        onOpenConversation: () => focusPanel('conversation'),
        onOpenProject: onOpenProject,
      ),
    ),
    'conversation': WorkspacePanelDescriptor(
      id: 'conversation',
      title: 'AI Conversation',
      label: 'Chat',
      icon: Icons.chat_outlined,
      // The header and composer, wrapped onto more lines in a narrow
      // split, plus a few lines of the chat.
      minHeight: 420,
      builder: (context) => ConversationPanel(
        store: store,
        onOpenFile: (path, line) => openInFiles(
          context,
          store,
          path,
          line: line,
          showFiles: () => focusPanel('files'),
        ),
        onOpenTerminal: () => focusPanel('terminal'),
        onReviewChanges:
            onReviewChanges ??
            () {
              store.refreshChangedFiles();
              focusPanel('changes');
              focusPanel('diff');
            },
      ),
    ),
    'changes': WorkspacePanelDescriptor(
      id: 'changes',
      title: 'Changed Files',
      label: 'Changes',
      icon: Icons.difference_outlined,
      builder: (_) => ChangedFilesPanel(
        store: store,
        onFileSelected: () => focusPanel('diff'),
      ),
    ),
    'diff': WorkspacePanelDescriptor(
      id: 'diff',
      title: 'Diff Viewer',
      label: 'Diff',
      icon: Icons.compare_arrows,
      builder: (_) => GraphicalDiffViewer(store: store),
    ),
    'files': WorkspacePanelDescriptor(
      id: 'files',
      title: 'Files',
      icon: Icons.folder_open,
      builder: (_) => FileExplorerPanel(store: store),
    ),
    'history': WorkspacePanelDescriptor(
      id: 'history',
      title: 'Git & Worktrees',
      label: 'Git',
      icon: Icons.history,
      builder: (_) => GitHistoryPanel(store: store),
    ),
    'runners': WorkspacePanelDescriptor(
      id: 'runners',
      title: 'App Runner',
      label: 'Run',
      icon: Icons.play_arrow_outlined,
      builder: (_) => RunnerPanel(store: store),
    ),
    'logs': WorkspacePanelDescriptor(
      id: 'logs',
      title: 'Runner Logs',
      label: 'Logs',
      icon: Icons.receipt_long_outlined,
      builder: (_) => RunnerLogsPanel(store: store),
    ),
    'terminal': WorkspacePanelDescriptor(
      id: 'terminal',
      title: 'Terminal',
      icon: Icons.terminal,
      builder: (_) => TerminalPanel(store: store),
    ),
    'diagnostics': WorkspacePanelDescriptor(
      id: 'diagnostics',
      title: 'Diagnostics',
      label: 'Diagnose',
      icon: Icons.troubleshoot,
      builder: (_) => DiagnosticsPanel(store: store),
    ),
    'memory': WorkspacePanelDescriptor(
      id: 'memory',
      title: 'Memory',
      icon: Icons.psychology_outlined,
      builder: (_) => MemoryPanel(store: store),
    ),
    'settings': WorkspacePanelDescriptor(
      id: 'settings',
      title: 'Settings',
      icon: Icons.settings_outlined,
      builder: (_) => SettingsPanel(store: store),
    ),
  };
}
