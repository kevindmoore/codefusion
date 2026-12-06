import 'package:core/core.dart';

/// Answers "can this Mac run that local model right now?" for Auto.
///
/// A local model is an OpenCode id `<server>/<model>`, such as
/// `lmstudio/google/gemma-4-31b-qat`. It counts as available when the router
/// model's server (Settings → Router model) lists `<model>` at `/models`, so
/// a closed LM Studio sends the turn to the routing table instead of failing.
/// The server's list is cached for [ttl] so routing doesn't add a request to
/// every turn.
class LocalModelCheck {
  LocalModelCheck({
    required this._listModels,
    DateTime Function()? now,
    this.ttl = const Duration(seconds: 30),
  }) : _now = now ?? DateTime.now;

  final Future<List<String>> Function(RouterEndpointConfig) _listModels;
  final DateTime Function() _now;
  final Duration ttl;

  String? _cachedUrl;
  DateTime? _cachedAt;
  List<String> _served = const [];

  /// Whether [model] (an OpenCode id) is served by the router's server.
  Future<bool> isServed(RouterEndpointConfig config, String model) async {
    if (config.baseUrl.trim().isEmpty) return false;
    return matches(model, await served(config));
  }

  /// Model ids the router's server lists; empty if it can't be reached.
  Future<List<String>> served(RouterEndpointConfig config) async {
    final url = config.baseUrl.trim();
    final at = _cachedAt;
    if (url == _cachedUrl && at != null && _now().difference(at) < ttl) {
      return _served;
    }
    try {
      _served = await _listModels(config);
    } catch (_) {
      _served = const [];
    }
    _cachedUrl = url;
    _cachedAt = _now();
    return _served;
  }

  /// Forgets the cached list, e.g. after the user changes the settings.
  void reset() => _cachedAt = null;

  /// Whether the OpenCode id [openCodeId] names one of [served]. Ollama
  /// lists `llama3:latest` where OpenCode says `ollama/llama3`.
  static bool matches(String openCodeId, List<String> served) {
    final slash = openCodeId.indexOf('/');
    if (slash <= 0) return false;
    final name = openCodeId.substring(slash + 1);
    return served.any((s) => s == name || s.startsWith('$name:'));
  }

  /// The OpenCode ids in [openCodeIds] whose model the server serves.
  static List<String> localOf(List<String> openCodeIds, List<String> served) =>
      [
        for (final id in openCodeIds)
          if (matches(id, served)) id,
      ];
}
