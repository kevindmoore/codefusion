import 'package:core/core.dart';
import 'package:providers/providers.dart';

/// Which providers this Host can actually run, from each adapter's
/// `isAvailable()` (is the CLI installed?), cached for [maxAge].
///
/// Every adapter is registered whether or not its CLI is installed, so
/// "registered" is not "available": Auto routing must not pick a provider
/// that would fail to start.
class ProviderAvailability {
  ProviderAvailability(
    this.registry, {
    this.maxAge = const Duration(minutes: 2),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ProviderRegistry registry;
  final Duration maxAge;
  final DateTime Function() _now;
  final _cache = <ProviderKind, ({bool available, DateTime at})>{};

  /// A synchronous check backed by fresh results for every provider.
  Future<bool Function(ProviderKind)> snapshot() async {
    await Future.wait(ProviderKind.values.map(isAvailable));
    return (kind) => _cache[kind]?.available ?? false;
  }

  /// Whether [kind] has an adapter whose CLI is installed.
  Future<bool> isAvailable(ProviderKind kind) async {
    final cached = _cache[kind];
    if (cached != null && _now().difference(cached.at) < maxAge) {
      return cached.available;
    }
    final adapter = registry.get(kind);
    var available = false;
    if (adapter != null) {
      try {
        available = await adapter.isAvailable().timeout(
          const Duration(seconds: 5),
        );
      } catch (_) {
        available = false;
      }
    }
    _cache[kind] = (available: available, at: _now());
    return available;
  }
}
