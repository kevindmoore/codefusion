import 'package:core/src/models/router_backend.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'router_endpoint_config.freezed.dart';
part 'router_endpoint_config.g.dart';

/// How Auto mode classifies turns: Claude Haiku through the signed-in
/// `claude` CLI (the default), or the user's own OpenAI-compatible server.
/// CodeFusion never assumes a local server; it only connects to this one.
@freezed
abstract class RouterEndpointConfig with _$RouterEndpointConfig {
  const RouterEndpointConfig._();

  const factory RouterEndpointConfig({
    /// Which router classifies turns. A file saved before this field
    /// existed reads as [RouterBackend.local] when it names a server and
    /// model; see [RouterEndpointConfig.fromJson].
    @JsonKey(readValue: RouterEndpointConfig._readBackend)
    @Default(RouterBackend.claude)
    RouterBackend backend,

    /// Claude model alias the CLI router uses, e.g. `haiku`.
    @Default(RouterEndpointConfig.defaultClaudeModel) String claudeModel,

    /// For example `http://127.0.0.1:1234/v1`. Empty means not configured.
    /// Also where the [localModel] is looked up, whatever the [backend].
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

  static const defaultClaudeModel = 'haiku';

  factory RouterEndpointConfig.fromJson(Map<String, Object?> json) =>
      _$RouterEndpointConfigFromJson(json);

  /// A config saved without `backend` predates the Claude router: it stays
  /// on its local server when it names one, otherwise it uses Claude.
  static Object? _readBackend(Map<dynamic, dynamic> json, String key) {
    final saved = json[key];
    if (saved != null) return saved;
    final legacyLocal =
        '${json['baseUrl'] ?? ''}'.trim().isNotEmpty &&
        '${json['model'] ?? ''}'.trim().isNotEmpty;
    return (legacyLocal ? RouterBackend.local : RouterBackend.claude).name;
  }

  /// Whether the chosen [backend] has what it needs. The Claude router
  /// still needs the Claude CLI installed; the Host checks that separately.
  bool get isConfigured => switch (backend) {
    RouterBackend.claude => claudeModel.trim().isNotEmpty,
    RouterBackend.local => baseUrl.trim().isNotEmpty && model.trim().isNotEmpty,
  };

  /// The model that classifies turns, as shown in the routing line.
  String get routerModel =>
      backend == RouterBackend.claude ? claudeModel.trim() : model.trim();

  /// Whether a turn classified as [kind]/[tier] should run on [localModel].
  bool runsLocally(String kind, int tier) =>
      localModel.trim().isNotEmpty && localCells.contains('$kind:$tier');
}
