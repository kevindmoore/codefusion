// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'routing_decision.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$RoutingDecision {

/// question | mechanical | build | debug | design
 String get kind;/// 1 (trivial) to 4 (broad or architectural).
 int get tier;/// The provider the turn runs on.
 ProviderKind get provider;/// Provider model id the turn will run on, e.g. `opus`.
 String get model;/// Effort level passed to the provider, e.g. `high`; `null` for
/// providers without effort levels.
 String? get effort; String get reason; double? get confidence;/// True when the router could not decide and a default was used.
 bool get fallback;/// Why the router fell back or adjusted the pick, if it did.
 String? get note;/// The router model that made the decision, when one did.
 String? get routerModel; int? get latencyMs;
/// Create a copy of RoutingDecision
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RoutingDecisionCopyWith<RoutingDecision> get copyWith => _$RoutingDecisionCopyWithImpl<RoutingDecision>(this as RoutingDecision, _$identity);

  /// Serializes this RoutingDecision to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as RoutingDecision;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RoutingDecision&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.tier, _this.tier) || other.tier == _this.tier)&&(identical(other.provider, _this.provider) || other.provider == _this.provider)&&(identical(other.model, _this.model) || other.model == _this.model)&&(identical(other.effort, _this.effort) || other.effort == _this.effort)&&(identical(other.reason, _this.reason) || other.reason == _this.reason)&&(identical(other.confidence, _this.confidence) || other.confidence == _this.confidence)&&(identical(other.fallback, _this.fallback) || other.fallback == _this.fallback)&&(identical(other.note, _this.note) || other.note == _this.note)&&(identical(other.routerModel, _this.routerModel) || other.routerModel == _this.routerModel)&&(identical(other.latencyMs, _this.latencyMs) || other.latencyMs == _this.latencyMs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as RoutingDecision;
  return Object.hash(runtimeType,_this.kind,_this.tier,_this.provider,_this.model,_this.effort,_this.reason,_this.confidence,_this.fallback,_this.note,_this.routerModel,_this.latencyMs);
}

@override
String toString() {
  final _this = this as RoutingDecision;
  return 'RoutingDecision(kind: ${_this.kind}, tier: ${_this.tier}, provider: ${_this.provider}, model: ${_this.model}, effort: ${_this.effort}, reason: ${_this.reason}, confidence: ${_this.confidence}, fallback: ${_this.fallback}, note: ${_this.note}, routerModel: ${_this.routerModel}, latencyMs: ${_this.latencyMs})';
}


}

/// @nodoc
abstract mixin class $RoutingDecisionCopyWith<$Res>  {
  factory $RoutingDecisionCopyWith(RoutingDecision value, $Res Function(RoutingDecision) _then) = _$RoutingDecisionCopyWithImpl;
@useResult
$Res call({
 String kind, int tier, ProviderKind provider, String model, String? effort, String reason, double? confidence, bool fallback, String? note, String? routerModel, int? latencyMs
});




}
/// @nodoc
class _$RoutingDecisionCopyWithImpl<$Res>
    implements $RoutingDecisionCopyWith<$Res> {
  _$RoutingDecisionCopyWithImpl(this._self, this._then);

  final RoutingDecision _self;
  final $Res Function(RoutingDecision) _then;

/// Create a copy of RoutingDecision
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? tier = null,Object? provider = null,Object? model = null,Object? effort = freezed,Object? reason = null,Object? confidence = freezed,Object? fallback = null,Object? note = freezed,Object? routerModel = freezed,Object? latencyMs = freezed,}) {
  return _then(RoutingDecision(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as int,provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as ProviderKind,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,effort: freezed == effort ? _self.effort : effort // ignore: cast_nullable_to_non_nullable
as String?,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,confidence: freezed == confidence ? _self.confidence : confidence // ignore: cast_nullable_to_non_nullable
as double?,fallback: null == fallback ? _self.fallback : fallback // ignore: cast_nullable_to_non_nullable
as bool,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String?,routerModel: freezed == routerModel ? _self.routerModel : routerModel // ignore: cast_nullable_to_non_nullable
as String?,latencyMs: freezed == latencyMs ? _self.latencyMs : latencyMs // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [RoutingDecision].
extension RoutingDecisionPatterns on RoutingDecision {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RoutingDecision value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RoutingDecision() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RoutingDecision value)  $default,){
final _that = this;
switch (_that) {
case _RoutingDecision():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RoutingDecision value)?  $default,){
final _that = this;
switch (_that) {
case _RoutingDecision() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String kind,  int tier,  ProviderKind provider,  String model,  String? effort,  String reason,  double? confidence,  bool fallback,  String? note,  String? routerModel,  int? latencyMs)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RoutingDecision() when $default != null:
return $default(_that.kind,_that.tier,_that.provider,_that.model,_that.effort,_that.reason,_that.confidence,_that.fallback,_that.note,_that.routerModel,_that.latencyMs);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String kind,  int tier,  ProviderKind provider,  String model,  String? effort,  String reason,  double? confidence,  bool fallback,  String? note,  String? routerModel,  int? latencyMs)  $default,) {final _that = this;
switch (_that) {
case _RoutingDecision():
return $default(_that.kind,_that.tier,_that.provider,_that.model,_that.effort,_that.reason,_that.confidence,_that.fallback,_that.note,_that.routerModel,_that.latencyMs);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String kind,  int tier,  ProviderKind provider,  String model,  String? effort,  String reason,  double? confidence,  bool fallback,  String? note,  String? routerModel,  int? latencyMs)?  $default,) {final _that = this;
switch (_that) {
case _RoutingDecision() when $default != null:
return $default(_that.kind,_that.tier,_that.provider,_that.model,_that.effort,_that.reason,_that.confidence,_that.fallback,_that.note,_that.routerModel,_that.latencyMs);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RoutingDecision extends RoutingDecision {
  const _RoutingDecision({required this.kind, required this.tier, this.provider = ProviderKind.claudeCode, required this.model, this.effort, this.reason = '', this.confidence, this.fallback = false, this.note, this.routerModel, this.latencyMs}): super._();
  factory _RoutingDecision.fromJson(Map<String, dynamic> json) => _$RoutingDecisionFromJson(json);

/// question | mechanical | build | debug | design
@override final  String kind;
/// 1 (trivial) to 4 (broad or architectural).
@override final  int tier;
/// The provider the turn runs on.
@override@JsonKey() final  ProviderKind provider;
/// Provider model id the turn will run on, e.g. `opus`.
@override final  String model;
/// Effort level passed to the provider, e.g. `high`; `null` for
/// providers without effort levels.
@override final  String? effort;
@override@JsonKey() final  String reason;
@override final  double? confidence;
/// True when the router could not decide and a default was used.
@override@JsonKey() final  bool fallback;
/// Why the router fell back or adjusted the pick, if it did.
@override final  String? note;
/// The router model that made the decision, when one did.
@override final  String? routerModel;
@override final  int? latencyMs;

/// Create a copy of RoutingDecision
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RoutingDecisionCopyWith<_RoutingDecision> get copyWith => __$RoutingDecisionCopyWithImpl<_RoutingDecision>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RoutingDecisionToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RoutingDecision&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.tier, tier) || other.tier == tier)&&(identical(other.provider, provider) || other.provider == provider)&&(identical(other.model, model) || other.model == model)&&(identical(other.effort, effort) || other.effort == effort)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.confidence, confidence) || other.confidence == confidence)&&(identical(other.fallback, fallback) || other.fallback == fallback)&&(identical(other.note, note) || other.note == note)&&(identical(other.routerModel, routerModel) || other.routerModel == routerModel)&&(identical(other.latencyMs, latencyMs) || other.latencyMs == latencyMs));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,kind,tier,provider,model,effort,reason,confidence,fallback,note,routerModel,latencyMs);
}

@override
String toString() {
    return 'RoutingDecision(kind: $kind, tier: $tier, provider: $provider, model: $model, effort: $effort, reason: $reason, confidence: $confidence, fallback: $fallback, note: $note, routerModel: $routerModel, latencyMs: $latencyMs)';
}


}

/// @nodoc
abstract mixin class _$RoutingDecisionCopyWith<$Res> implements $RoutingDecisionCopyWith<$Res> {
  factory _$RoutingDecisionCopyWith(_RoutingDecision value, $Res Function(_RoutingDecision) _then) = __$RoutingDecisionCopyWithImpl;
@override @useResult
$Res call({
 String kind, int tier, ProviderKind provider, String model, String? effort, String reason, double? confidence, bool fallback, String? note, String? routerModel, int? latencyMs
});




}
/// @nodoc
class __$RoutingDecisionCopyWithImpl<$Res>
    implements _$RoutingDecisionCopyWith<$Res> {
  __$RoutingDecisionCopyWithImpl(this._self, this._then);

  final _RoutingDecision _self;
  final $Res Function(_RoutingDecision) _then;

/// Create a copy of RoutingDecision
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? tier = null,Object? provider = null,Object? model = null,Object? effort = freezed,Object? reason = null,Object? confidence = freezed,Object? fallback = null,Object? note = freezed,Object? routerModel = freezed,Object? latencyMs = freezed,}) {
  return _then(_RoutingDecision(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as int,provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as ProviderKind,model: null == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String,effort: freezed == effort ? _self.effort : effort // ignore: cast_nullable_to_non_nullable
as String?,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,confidence: freezed == confidence ? _self.confidence : confidence // ignore: cast_nullable_to_non_nullable
as double?,fallback: null == fallback ? _self.fallback : fallback // ignore: cast_nullable_to_non_nullable
as bool,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String?,routerModel: freezed == routerModel ? _self.routerModel : routerModel // ignore: cast_nullable_to_non_nullable
as String?,latencyMs: freezed == latencyMs ? _self.latencyMs : latencyMs // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

// dart format on
