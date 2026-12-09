// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'router_endpoint_config.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
RouterEndpointConfig _$RouterEndpointConfigFromJson(
  Map<String, dynamic> json
) {
    return _RouterConfig.fromJson(
      json
    );
}

/// @nodoc
mixin _$RouterEndpointConfig {

/// Which router classifies turns. A file saved before this field
/// existed reads as [RouterBackend.local] when it names a server and
/// model; see [RouterEndpointConfig.fromJson].
@JsonKey(readValue: RouterEndpointConfig._readBackend) RouterBackend get backend;/// Claude model alias the CLI router uses, e.g. `haiku`.
 String get claudeModel;/// For example `http://127.0.0.1:1234/v1`. Empty means not configured.
/// Also where the [localModel] is looked up, whatever the [backend].
 String get baseUrl;/// Model id as listed by the server's `/v1/models`.
 String get model;/// Optional bearer token for servers that need one.
 String? get apiKey;/// Optional OpenAI `reasoning_effort`, e.g. `none` for thinking models.
 String? get reasoningEffort;/// Per-decision timeout; on expiry the turn falls back. A warm 31B model
/// answers in ~1 s, but its first call after idling can take several.
 int get timeoutMs;/// Lets the routing table pick Fable; otherwise those cells use Opus.
 bool get allowFable;/// Most Fable turns per day; past it, Fable cells use Opus. 0 = no cap.
 int get fableDailyCap;/// The user's routing-table edits: kind -> four `model:effort` cells.
/// Only changed rows are stored; see `RoutingCells`.
 Map<String, List<String>> get routingTable;/// OpenCode model id that runs small turns on this Mac, e.g.
/// `lmstudio/google/gemma-4-31b-qat`. Empty means local turns are off.
 String get localModel;/// The `kind:tier` cells that run on [localModel] when it is set and
/// its server has it; every other cell uses the routing table.
 List<String> get localCells;
/// Create a copy of RouterEndpointConfig
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RouterEndpointConfigCopyWith<RouterEndpointConfig> get copyWith => _$RouterEndpointConfigCopyWithImpl<RouterEndpointConfig>(this as RouterEndpointConfig, _$identity);

  /// Serializes this RouterEndpointConfig to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as RouterEndpointConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RouterEndpointConfig&&(identical(other.backend, _this.backend) || other.backend == _this.backend)&&(identical(other.claudeModel, _this.claudeModel) || other.claudeModel == _this.claudeModel)&&(identical(other.baseUrl, _this.baseUrl) || other.baseUrl == _this.baseUrl)&&(identical(other.model, _this.model) || other.model == _this.model)&&(identical(other.apiKey, _this.apiKey) || other.apiKey == _this.apiKey)&&(identical(other.reasoningEffort, _this.reasoningEffort) || other.reasoningEffort == _this.reasoningEffort)&&(identical(other.timeoutMs, _this.timeoutMs) || other.timeoutMs == _this.timeoutMs)&&(identical(other.allowFable, _this.allowFable) || other.allowFable == _this.allowFable)&&(identical(other.fableDailyCap, _this.fableDailyCap) || other.fableDailyCap == _this.fableDailyCap)&&const DeepCollectionEquality().equals(other.routingTable, _this.routingTable)&&(identical(other.localModel, _this.localModel) || other.localModel == _this.localModel)&&const DeepCollectionEquality().equals(other.localCells, _this.localCells));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as RouterEndpointConfig;
  return Object.hash(runtimeType,_this.backend,_this.claudeModel,_this.baseUrl,_this.model,_this.apiKey,_this.reasoningEffort,_this.timeoutMs,_this.allowFable,_this.fableDailyCap,const DeepCollectionEquality().hash(_this.routingTable),_this.localModel,const DeepCollectionEquality().hash(_this.localCells));
}

@override
String toString() {
  final _this = this as RouterEndpointConfig;
  return 'RouterEndpointConfig(backend: ${_this.backend}, claudeModel: ${_this.claudeModel}, baseUrl: ${_this.baseUrl}, model: ${_this.model}, apiKey: ${_this.apiKey}, reasoningEffort: ${_this.reasoningEffort}, timeoutMs: ${_this.timeoutMs}, allowFable: ${_this.allowFable}, fableDailyCap: ${_this.fableDailyCap}, routingTable: ${_this.routingTable}, localModel: ${_this.localModel}, localCells: ${_this.localCells})';
}


}

/// @nodoc
abstract mixin class $RouterEndpointConfigCopyWith<$Res>  {
  factory $RouterEndpointConfigCopyWith(RouterEndpointConfig value, $Res Function(RouterEndpointConfig) _then) = _$RouterEndpointConfigCopyWithImpl;
@useResult
$Res call({
@JsonKey(readValue: RouterEndpointConfig._readBackend) RouterBackend backend, String claudeModel, String baseUrl, String model, String? apiKey, String? reasoningEffort, int timeoutMs, bool allowFable, int fableDailyCap, Map<String, List<String>> routingTable, String localModel, List<String> localCells
});




}
/// @nodoc
class _$RouterEndpointConfigCopyWithImpl<$Res>
    implements $RouterEndpointConfigCopyWith<$Res> {
  _$RouterEndpointConfigCopyWithImpl(this._self, this._then);

  final RouterEndpointConfig _self;
  final $Res Function(RouterEndpointConfig) _then;

/// Create a copy of RouterEndpointConfig
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? backend = null,Object? claudeModel = null,Object? baseUrl = null,Object? model = null,Object? apiKey = freezed,Object? reasoningEffort = freezed,Object? timeoutMs = null,Object? allowFable = null,Object? fableDailyCap = null,Object? routingTable = null,Object? localModel = null,Object? localCells = null,}) {
  return _then(RouterEndpointConfig(
backend: null == backend ? _self.backend : backend // ignore: cast_nullable_to_non_nullable
as RouterBackend,claudeModel: null == claudeModel ? _self.claudeModel : claudeModel // ignore: cast_nullable_to_non_nullable
as String,baseUrl: null == baseUrl ? _self.baseUrl : baseUrl // ignore: cast_nullable_to_non_nullable
as String,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,apiKey: freezed == apiKey ? _self.apiKey : apiKey // ignore: cast_nullable_to_non_nullable
as String?,reasoningEffort: freezed == reasoningEffort ? _self.reasoningEffort : reasoningEffort // ignore: cast_nullable_to_non_nullable
as String?,timeoutMs: null == timeoutMs ? _self.timeoutMs : timeoutMs // ignore: cast_nullable_to_non_nullable
as int,allowFable: null == allowFable ? _self.allowFable : allowFable // ignore: cast_nullable_to_non_nullable
as bool,fableDailyCap: null == fableDailyCap ? _self.fableDailyCap : fableDailyCap // ignore: cast_nullable_to_non_nullable
as int,routingTable: null == routingTable ? _self.routingTable : routingTable // ignore: cast_nullable_to_non_nullable
as Map<String, List<String>>,localModel: null == localModel ? _self.localModel : localModel // ignore: cast_nullable_to_non_nullable
as String,localCells: null == localCells ? _self.localCells : localCells // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [RouterEndpointConfig].
extension RouterEndpointConfigPatterns on RouterEndpointConfig {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RouterConfig value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RouterConfig() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RouterConfig value)  $default,){
final _that = this;
switch (_that) {
case _RouterConfig():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RouterConfig value)?  $default,){
final _that = this;
switch (_that) {
case _RouterConfig() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(readValue: RouterEndpointConfig._readBackend)  RouterBackend backend,  String claudeModel,  String baseUrl,  String model,  String? apiKey,  String? reasoningEffort,  int timeoutMs,  bool allowFable,  int fableDailyCap,  Map<String, List<String>> routingTable,  String localModel,  List<String> localCells)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RouterConfig() when $default != null:
return $default(_that.backend,_that.claudeModel,_that.baseUrl,_that.model,_that.apiKey,_that.reasoningEffort,_that.timeoutMs,_that.allowFable,_that.fableDailyCap,_that.routingTable,_that.localModel,_that.localCells);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(readValue: RouterEndpointConfig._readBackend)  RouterBackend backend,  String claudeModel,  String baseUrl,  String model,  String? apiKey,  String? reasoningEffort,  int timeoutMs,  bool allowFable,  int fableDailyCap,  Map<String, List<String>> routingTable,  String localModel,  List<String> localCells)  $default,) {final _that = this;
switch (_that) {
case _RouterConfig():
return $default(_that.backend,_that.claudeModel,_that.baseUrl,_that.model,_that.apiKey,_that.reasoningEffort,_that.timeoutMs,_that.allowFable,_that.fableDailyCap,_that.routingTable,_that.localModel,_that.localCells);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(readValue: RouterEndpointConfig._readBackend)  RouterBackend backend,  String claudeModel,  String baseUrl,  String model,  String? apiKey,  String? reasoningEffort,  int timeoutMs,  bool allowFable,  int fableDailyCap,  Map<String, List<String>> routingTable,  String localModel,  List<String> localCells)?  $default,) {final _that = this;
switch (_that) {
case _RouterConfig() when $default != null:
return $default(_that.backend,_that.claudeModel,_that.baseUrl,_that.model,_that.apiKey,_that.reasoningEffort,_that.timeoutMs,_that.allowFable,_that.fableDailyCap,_that.routingTable,_that.localModel,_that.localCells);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RouterConfig extends RouterEndpointConfig {
  const _RouterConfig({@JsonKey(readValue: RouterEndpointConfig._readBackend) this.backend = RouterBackend.claude, this.claudeModel = RouterEndpointConfig.defaultClaudeModel, this.baseUrl = '', this.model = '', this.apiKey, this.reasoningEffort, this.timeoutMs = 8000, this.allowFable = false, this.fableDailyCap = 5,  Map<String, List<String>> routingTable = const <String, List<String>>{}, this.localModel = '',  List<String> localCells = RouterEndpointConfig.defaultLocalCells}): _routingTable = routingTable,_localCells = localCells,super._();
  factory _RouterConfig.fromJson(Map<String, dynamic> json) => _$RouterConfigFromJson(json);

/// Which router classifies turns. A file saved before this field
/// existed reads as [RouterBackend.local] when it names a server and
/// model; see [RouterEndpointConfig.fromJson].
@override@JsonKey(readValue: RouterEndpointConfig._readBackend) final  RouterBackend backend;
/// Claude model alias the CLI router uses, e.g. `haiku`.
@override@JsonKey() final  String claudeModel;
/// For example `http://127.0.0.1:1234/v1`. Empty means not configured.
/// Also where the [localModel] is looked up, whatever the [backend].
@override@JsonKey() final  String baseUrl;
/// Model id as listed by the server's `/v1/models`.
@override@JsonKey() final  String model;
/// Optional bearer token for servers that need one.
@override final  String? apiKey;
/// Optional OpenAI `reasoning_effort`, e.g. `none` for thinking models.
@override final  String? reasoningEffort;
/// Per-decision timeout; on expiry the turn falls back. A warm 31B model
/// answers in ~1 s, but its first call after idling can take several.
@override@JsonKey() final  int timeoutMs;
/// Lets the routing table pick Fable; otherwise those cells use Opus.
@override@JsonKey() final  bool allowFable;
/// Most Fable turns per day; past it, Fable cells use Opus. 0 = no cap.
@override@JsonKey() final  int fableDailyCap;
/// The user's routing-table edits: kind -> four `model:effort` cells.
/// Only changed rows are stored; see `RoutingCells`.
 final  Map<String, List<String>> _routingTable;
/// The user's routing-table edits: kind -> four `model:effort` cells.
/// Only changed rows are stored; see `RoutingCells`.
@override@JsonKey() Map<String, List<String>> get routingTable {
  if (_routingTable is EqualUnmodifiableMapView) return _routingTable;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_routingTable);
}

/// OpenCode model id that runs small turns on this Mac, e.g.
/// `lmstudio/google/gemma-4-31b-qat`. Empty means local turns are off.
@override@JsonKey() final  String localModel;
/// The `kind:tier` cells that run on [localModel] when it is set and
/// its server has it; every other cell uses the routing table.
 final  List<String> _localCells;
/// The `kind:tier` cells that run on [localModel] when it is set and
/// its server has it; every other cell uses the routing table.
@override@JsonKey() List<String> get localCells {
  if (_localCells is EqualUnmodifiableListView) return _localCells;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_localCells);
}


/// Create a copy of RouterEndpointConfig
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RouterConfigCopyWith<_RouterConfig> get copyWith => __$RouterConfigCopyWithImpl<_RouterConfig>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RouterConfigToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RouterConfig&&(identical(other.backend, backend) || other.backend == backend)&&(identical(other.claudeModel, claudeModel) || other.claudeModel == claudeModel)&&(identical(other.baseUrl, baseUrl) || other.baseUrl == baseUrl)&&(identical(other.model, model) || other.model == model)&&(identical(other.apiKey, apiKey) || other.apiKey == apiKey)&&(identical(other.reasoningEffort, reasoningEffort) || other.reasoningEffort == reasoningEffort)&&(identical(other.timeoutMs, timeoutMs) || other.timeoutMs == timeoutMs)&&(identical(other.allowFable, allowFable) || other.allowFable == allowFable)&&(identical(other.fableDailyCap, fableDailyCap) || other.fableDailyCap == fableDailyCap)&&const DeepCollectionEquality().equals(other.routingTable, _routingTable)&&(identical(other.localModel, localModel) || other.localModel == localModel)&&const DeepCollectionEquality().equals(other.localCells, _localCells));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,backend,claudeModel,baseUrl,model,apiKey,reasoningEffort,timeoutMs,allowFable,fableDailyCap,const DeepCollectionEquality().hash(_routingTable),localModel,const DeepCollectionEquality().hash(_localCells));
}

@override
String toString() {
    return 'RouterEndpointConfig(backend: $backend, claudeModel: $claudeModel, baseUrl: $baseUrl, model: $model, apiKey: $apiKey, reasoningEffort: $reasoningEffort, timeoutMs: $timeoutMs, allowFable: $allowFable, fableDailyCap: $fableDailyCap, routingTable: $routingTable, localModel: $localModel, localCells: $localCells)';
}


}

/// @nodoc
abstract mixin class _$RouterConfigCopyWith<$Res> implements $RouterEndpointConfigCopyWith<$Res> {
  factory _$RouterConfigCopyWith(_RouterConfig value, $Res Function(_RouterConfig) _then) = __$RouterConfigCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(readValue: RouterEndpointConfig._readBackend) RouterBackend backend, String claudeModel, String baseUrl, String model, String? apiKey, String? reasoningEffort, int timeoutMs, bool allowFable, int fableDailyCap, Map<String, List<String>> routingTable, String localModel, List<String> localCells
});




}
/// @nodoc
class __$RouterConfigCopyWithImpl<$Res>
    implements _$RouterConfigCopyWith<$Res> {
  __$RouterConfigCopyWithImpl(this._self, this._then);

  final _RouterConfig _self;
  final $Res Function(_RouterConfig) _then;

/// Create a copy of RouterEndpointConfig
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? backend = null,Object? claudeModel = null,Object? baseUrl = null,Object? model = null,Object? apiKey = freezed,Object? reasoningEffort = freezed,Object? timeoutMs = null,Object? allowFable = null,Object? fableDailyCap = null,Object? routingTable = null,Object? localModel = null,Object? localCells = null,}) {
  return _then(_RouterConfig(
backend: null == backend ? _self.backend : backend // ignore: cast_nullable_to_non_nullable
as RouterBackend,claudeModel: null == claudeModel ? _self.claudeModel : claudeModel // ignore: cast_nullable_to_non_nullable
as String,baseUrl: null == baseUrl ? _self.baseUrl : baseUrl // ignore: cast_nullable_to_non_nullable
as String,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,apiKey: freezed == apiKey ? _self.apiKey : apiKey // ignore: cast_nullable_to_non_nullable
as String?,reasoningEffort: freezed == reasoningEffort ? _self.reasoningEffort : reasoningEffort // ignore: cast_nullable_to_non_nullable
as String?,timeoutMs: null == timeoutMs ? _self.timeoutMs : timeoutMs // ignore: cast_nullable_to_non_nullable
as int,allowFable: null == allowFable ? _self.allowFable : allowFable // ignore: cast_nullable_to_non_nullable
as bool,fableDailyCap: null == fableDailyCap ? _self.fableDailyCap : fableDailyCap // ignore: cast_nullable_to_non_nullable
as int,routingTable: null == routingTable ? _self._routingTable : routingTable // ignore: cast_nullable_to_non_nullable
as Map<String, List<String>>,localModel: null == localModel ? _self.localModel : localModel // ignore: cast_nullable_to_non_nullable
as String,localCells: null == localCells ? _self._localCells : localCells // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
