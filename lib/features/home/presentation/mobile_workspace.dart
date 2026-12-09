import 'package:codefusion/app/keyboard_height.dart';
import 'package:codefusion/app/keyboard_safe_panel.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Compact single-panel workspace with bottom navigation for phone-sized
/// viewports (`width < 760`).
class MobileWorkspace extends StatefulWidget {
  const MobileWorkspace({
    super.key,
    required this.activePanelId,
    required this.registry,
    this.conversationOpenRequests,
  });

  final Signal<String> activePanelId;
  final Map<String, WorkspacePanelDescriptor> registry;

  /// Bumped when the user opens or creates a conversation; the workspace
  /// then switches to the Chat tab. Automatic reselection (startup, project
  /// switch, sync) doesn't bump it, so it never yanks the user off the
  /// panel they are on.
  final Signal<int>? conversationOpenRequests;

  @override
  State<MobileWorkspace> createState() => _MobileWorkspaceState();
}

class _MobileWorkspaceState extends State<MobileWorkspace> {
  void Function()? _disposeFollowChat;
  void Function()? _disposeHistory;
  final _history = signal<List<String>>([]);
  late String _lastPanelId;
  bool _popping = false;

  static const _maxHistory = 20;

  @override
  void initState() {
    super.initState();
    _lastPanelId = widget.activePanelId.peek();
    _disposeHistory = effect(() {
      final current = widget.activePanelId.value;
      if (current == _lastPanelId) return;
      if (!_popping) {
        final next = [..._history.peek(), _lastPanelId];
        if (next.length > _maxHistory) {
          next.removeRange(0, next.length - _maxHistory);
        }
        _history.value = next;
      }
      _lastPanelId = current;
    });
    final requests = widget.conversationOpenRequests;
    if (requests == null) return;
    final initial = requests.peek();
    _disposeFollowChat = effect(() {
      if (requests.value != initial) {
        widget.activePanelId.value = 'conversation';
      }
    });
  }

  @override
  void dispose() {
    _disposeFollowChat?.call();
    _disposeHistory?.call();
    super.dispose();
  }

  void _popHistory() {
    final stack = _history.peek();
    if (stack.isEmpty) return;
    final previous = stack.last;
    _history.value = stack.sublist(0, stack.length - 1);
    _popping = true;
    _lastPanelId = previous;
    widget.activePanelId.value = previous;
    _popping = false;
  }

  Signal<String> get activePanelId => widget.activePanelId;

  Map<String, WorkspacePanelDescriptor> get registry => widget.registry;

  static const _primaryTabs = <String>[
    'projects',
    'conversation',
    'changes',
    'diff',
  ];

  static const _secondaryPanels = <String>[
    'files',
    'history',
    'runners',
    'logs',
    'diagnostics',
    'memory',
    'settings',
  ];

  Future<void> _showMoreSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      // Grow to fit every panel (scrolling only past the screen height), so
      // the last ones are not hidden below the default half-height sheet.
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final id in _secondaryPanels)
              if (registry[id] case final desc?)
                ListTile(
                  leading: Icon(desc.icon),
                  title: Text(desc.title),
                  selected: activePanelId.value == id,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    activePanelId.value = id;
                  },
                ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final currentId = activePanelId.value;
        final canPop = _history.value.isEmpty;
        final desc =
            registry[currentId] ??
            registry['conversation'] ??
            registry.values.first;
        // The on-screen keyboard already takes ~40% of a phone's height;
        // give the rest to the panel rather than the nav bar. The height
        // comes from the window: under the Scaffold, MediaQuery reports 0.
        return PopScope(
          canPop: canPop,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _popHistory();
          },
          child: KeyboardHeight(
            builder: (context, keyboard) => _body(context, desc, keyboard > 0),
          ),
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    WorkspacePanelDescriptor desc,
    bool keyboardOpen,
  ) {
    final primaryIndex = _primaryTabs.indexOf(desc.id);
    final selectedNavIndex = primaryIndex >= 0 ? primaryIndex : 4;
    return Column(
      children: [
        Expanded(
          child: KeyedSubtree(
            key: ValueKey('mobile-panel-${desc.id}'),
            // With the keyboard up the panel scrolls as a page rather
            // than overflowing (Fold cover screen, small phones).
            child: KeyboardSafePanel(
              // The chat ends in the composer, so keep it in view.
              pinBottom: desc.id == 'conversation',
              child: desc.builder(context),
            ),
          ),
        ),
        if (!keyboardOpen)
          NavigationBar(
            height: 64,
            selectedIndex: selectedNavIndex,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (index) {
              if (index < _primaryTabs.length) {
                activePanelId.value = _primaryTabs[index];
              } else {
                _showMoreSheet(context);
              }
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.folder_outlined),
                label: 'Projects',
              ),
              NavigationDestination(
                icon: Icon(Icons.chat_outlined),
                label: 'Chat',
              ),
              NavigationDestination(
                icon: Icon(Icons.difference_outlined),
                label: 'Changes',
              ),
              NavigationDestination(
                icon: Icon(Icons.compare_arrows),
                label: 'Diff',
              ),
              NavigationDestination(
                icon: Icon(Icons.apps_outlined),
                label: 'More',
              ),
            ],
          ),
      ],
    );
  }
}
