import 'package:freezed_annotation/freezed_annotation.dart';

part 'router_endpoint_config.freezed.dart';
part 'router_endpoint_config.g.dart';

/// The user's own OpenAI-compatible server that classifies turns for Auto
/// mode. CodeFusion never assumes a server; it only connects to this one.
@freezed
abstract class RouterEndpointConfig with _$RouterEndpointConfig {
  const RouterEndpointConfig._();

  const factory RouterEndpointConfig({
    /// For example `http://127.0.0.1:1234/v1`. Empty means not configured.
    @Default('') String baseUrl,

    /// Model id as listed by the server's `/v1/models`.
    @Default('') String model,

    /// Optional bearer token for servers that need one.
    String? apiKey,

    /// Optional OpenAI `reasoning_effort`, e.g. `none` for thinking models.
    String? reasoningEffort,

    /// Per-decision timeout; on expiry the turn falls back. A warm 31B model
    /// answers in ~1 s, but its first call after idling can take several.
    @Default(8000) int timeoutMs,

    /// Lets the routing table pick Fable; otherwise those cells use Opus.
    @Default(false) bool allowFable,

    /// Most Fable turns per day; past it, Fable cells use Opus. 0 = no cap.
    @Default(5) int fableDailyCap,

    /// The user's routing-table edits: kind -> four `model:effort` cells.
    /// Only changed rows are stored; see `RoutingCells`.
    @Default(<String, List<String>>{}) Map<String, List<String>> routingTable,

    /// OpenCode model id that runs small turns on this Mac, e.g.
    /// `lmstudio/google/gemma-4-31b-qat`. Empty means local turns are off.
    @Default('') String localModel,

    /// The `kind:tier` cells that run on [localModel] when it is set and
    /// its server has it; every other cell uses the routing table.
    @Default(RouterEndpointConfig.defaultLocalCells) List<String> localCells,
  }) = _RouterConfig;

  /// Small questions and one-line mechanical edits.
  static const defaultLocalCells = ['question:1', 'question:2', 'mechanical:1'];

  factory RouterEndpointConfig.fromJson(Map<String, Object?> json) =>
      _$RouterEndpointConfigFromJson(json);

  bool get isConfigured => baseUrl.trim().isNotEmpty && model.trim().isNotEmpty;

  /// Whether a turn classified as [kind]/[tier] should run on [localModel].
  bool runsLocally(String kind, int tier) =>
      localModel.trim().isNotEmpty && localCells.contains('$kind:$tier');
}
