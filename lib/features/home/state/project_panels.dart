import 'dart:async';
import 'dart:convert';

import 'package:codefusion/features/home/state/default_dock_layouts.dart';
import 'package:codefusion/features/workspace/dock_layout_ops.dart';
import 'package:codefusion/features/workspace/dock_node.dart';
import 'package:host_client/host_client.dart';
import 'package:signals/signals_flutter.dart';

/// How one project's panels are arranged: the docks with their front tabs
/// and sizes (for a wide and for a narrow window), and which panels are
/// maximized or minimized.
typedef PanelView = ({
  DockNode desktop,
  DockNode tablet,
  String? maximized,
  List<String> minimized,
});

/// The docked panels, remembered separately for each project and saved on
/// the Host. There used to be one arrangement for all projects, so opening
/// the App Runner in one project showed it in every other.
class ProjectPanels {
  ProjectPanels(this._client, this._projectId, {this.saves = true}) {
    _view = _firstView();
    _disposeFollow = effect(() {
      final id = _projectId.value;
      untracked(() => _show(id));
    });
    _disposeWatch = effect(() {
      final PanelView view = (
        desktop: desktop.value,
        tablet: tabletLayout.value,
        maximized: maximized.value,
        minimized: minimized.value,
      );
      untracked(() => _changed(view));
    });
  }

  /// Every project's view, by project id.
  static const viewsId = 'workspace-projects-v1';

  /// The one arrangement all projects shared before. A project without a
  /// view of its own starts from it, with the first tab of each dock in
  /// front.
  static const sharedId = 'workspace-v2';

  final HostClient _client;
  final ReadonlySignal<String?> _projectId;

  /// False on a phone, which has no docks: it must not replace what the
  /// desktop saved.
  final bool saves;

  final desktop = signal<DockNode>(defaultDesktopLayout);
  final tabletLayout = signal<DockNode>(defaultTabletLayout);
  final maximized = signal<String?>(null);
  final minimized = signal<List<String>>(const []);

  /// Whether the window is narrow enough for the two-column layout.
  bool isTablet = false;
  Signal<DockNode> get layout => isTablet ? tabletLayout : desktop;

  final _views = <String, PanelView>{};
  DockNode _base = defaultDesktopLayout;
  String? _shownId;

  /// What is on screen; tells a change by the user from a project's view
  /// being put back.
  late PanelView _view;

  bool _loaded = false;
  bool _saveQueued = false;
  bool _disposed = false;
  late final void Function() _disposeFollow;
  late final void Function() _disposeWatch;

  PanelView _firstView() => (
    desktop: withFirstTabs(_base),
    tablet: defaultTabletLayout,
    maximized: null,
    minimized: const [],
  );

  void _show(String? projectId) {
    _shownId = projectId;
    _apply(_views[projectId] ?? _firstView());
    // The Host may have come up after the app did.
    if (!_loaded) unawaited(load());
  }

  void _apply(PanelView view) {
    _view = view;
    batch(() {
      desktop.value = view.desktop;
      tabletLayout.value = view.tablet;
      maximized.value = view.maximized;
      minimized.value = view.minimized;
    });
  }

  void _changed(PanelView view) {
    if (view == _view) return;
    _view = view;
    final id = _shownId;
    if (id == null) return;
    _views[id] = view;
    _queueSave();
  }

  /// Reads the saved views. Anything changed since the app started wins.
  Future<void> load() async {
    if (!saves || _loaded || !_client.isConnected) return;
    final String? shared;
    final String? saved;
    try {
      shared = await _client.loadLayoutJson(sharedId);
      saved = await _client.loadLayoutJson(viewsId);
    } catch (_) {
      // Not loaded, so nothing is saved over what the Host has.
      return;
    }
    if (_loaded || _disposed) return;
    _loaded = true;
    if (_decode(shared) case final json?) {
      try {
        _base = DockNode.fromJson(json);
      } catch (_) {}
    }
    for (final MapEntry(:key, :value) in (_decode(saved) ?? {}).entries) {
      if (_views.containsKey(key)) continue;
      try {
        _views[key] = _viewFromJson((value! as Map).cast<String, Object?>());
      } catch (_) {
        // One unreadable view must not lose the others.
      }
    }
    final current = _views[_shownId] ?? _firstView();
    if (current != _view) _apply(current);
  }

  static Map<String, Object?>? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return (jsonDecode(raw) as Map).cast<String, Object?>();
    } catch (_) {
      return null;
    }
  }

  /// Several changes at once (opening Changes and Diff) are saved once.
  void _queueSave() {
    if (!saves || _saveQueued) return;
    _saveQueued = true;
    scheduleMicrotask(() async {
      _saveQueued = false;
      if (_disposed || !_client.isConnected) return;
      await load();
      if (!_loaded) return;
      try {
        await _client.saveLayoutJson(
          id: viewsId,
          name: 'Panels per project',
          layoutJson: jsonEncode({
            for (final MapEntry(:key, :value) in _views.entries)
              key: _viewToJson(value),
          }),
        );
      } catch (_) {
        // Still remembered here; the next change saves it.
      }
    });
  }

  static Map<String, Object?> _viewToJson(PanelView view) => {
    'desktop': view.desktop.toJson(),
    'tablet': view.tablet.toJson(),
    'maximized': view.maximized,
    'minimized': view.minimized,
  };

  static PanelView _viewFromJson(Map<String, Object?> json) => (
    desktop: DockNode.fromJson((json['desktop']! as Map).cast()),
    tablet: DockNode.fromJson((json['tablet']! as Map).cast()),
    maximized: json['maximized'] as String?,
    minimized: (json['minimized']! as List).cast<String>(),
  );

  /// Brings [panelId] to the front, adding it when it was closed.
  void focus(String panelId) => batch(() {
    maximized.value = null;
    if (minimized.value.contains(panelId)) {
      minimized.value = [
        for (final id in minimized.value)
          if (id != panelId) id,
      ];
    }
    final next = showPanel(layout.value, panelId);
    if (!identical(next, layout.value)) layout.value = next;
  });

  void minimize(String panelId) => batch(() {
    if (maximized.value == panelId) maximized.value = null;
    if (!minimized.value.contains(panelId)) {
      minimized.value = [...minimized.value, panelId];
    }
  });

  void restoreAllMinimized() => minimized.value = const [];

  /// Puts the open project's panels back to the standard arrangement.
  void reset() => batch(() {
    maximized.value = null;
    minimized.value = const [];
    layout.value = isTablet ? defaultTabletLayout : defaultDesktopLayout;
  });

  void dispose() {
    _disposed = true;
    _disposeFollow();
    _disposeWatch();
  }
}
