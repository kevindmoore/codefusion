import 'dart:async';

import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:host_client/host_client.dart';
import 'package:signals/signals_flutter.dart';

/// Whether the Host can run Auto, so the model picker only offers it then:
/// the Claude router needs Claude Code installed, a local router needs its
/// server set up. Asked on connect, after router settings are saved, and at
/// most every [maxAge] otherwise. One per [WorkspaceStore].
class AutoRouterStatus {
  AutoRouterStatus._(this._store) {
    // A (re)connected Host may have a different router or Claude install.
    _disposeConnect = effect(() {
      if (_store.isConnected.value) unawaited(refresh(force: true));
    });
  }

  static final _byStore = Expando<AutoRouterStatus>();

  /// The status for [store], created on first use.
  static AutoRouterStatus of(WorkspaceStore store) =>
      _byStore[store] ??= AutoRouterStatus._(store);

  static const maxAge = Duration(minutes: 2);

  final WorkspaceStore _store;
  late final void Function() _disposeConnect;

  /// The Host's last answer, or `null` before one arrives.
  final status = signal<RouterStatus?>(null);
  DateTime? _askedAt;

  /// Whether Auto should be offered. Unknown (no answer yet, an older Host)
  /// counts as offered: the Host still falls back safely on its own.
  bool get offered => status.value?.autoAvailable != false;

  /// Why Auto is not offered, when the Host said.
  String? get reason => offered ? null : status.value?.reason;

  /// Asks the Host again unless the last answer is younger than [maxAge].
  Future<void> refresh({bool force = false}) async {
    final client = _store.client;
    if (!client.isConnected) return;
    final at = _askedAt;
    if (!force && at != null && DateTime.now().difference(at) < maxAge) {
      return;
    }
    _askedAt = DateTime.now();
    try {
      status.value = await client.getRouterStatus();
    } catch (_) {
      // An older Host without `router.status`: leave Auto offered.
    }
  }

  /// Stops following the connection (tests).
  void dispose() => _disposeConnect();
}
