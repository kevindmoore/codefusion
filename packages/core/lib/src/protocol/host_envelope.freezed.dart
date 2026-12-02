// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'host_envelope.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$HostEnvelope {

 HostEnvelopeType get type; String get method; String? get requestId; int? get seq; Map<String, Object?> get payload;
/// Create a copy of HostEnvelope
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HostEnvelopeCopyWith<HostEnvelope> get copyWith => _$HostEnvelopeCopyWithImpl<HostEnvelope>(this as HostEnvelope, _$identity);

  /// Serializes this HostEnvelope to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as HostEnvelope;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is HostEnvelope&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.method, _this.method) || other.method == _this.method)&&(identical(other.requestId, _this.requestId) || other.requestId == _this.requestId)&&(identical(other.seq, _this.seq) || other.seq == _this.seq)&&const DeepCollectionEquality().equals(other.payload, _this.payload));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as HostEnvelope;
  return Object.hash(runtimeType,_this.type,_this.method,_this.requestId,_this.seq,const DeepCollectionEquality().hash(_this.payload));
}

@override
String toString() {
  final _this = this as HostEnvelope;
  return 'HostEnvelope(type: ${_this.type}, method: ${_this.method}, requestId: ${_this.requestId}, seq: ${_this.seq}, payload: ${_this.payload})';
}


}

/// @nodoc
abstract mixin class $HostEnvelopeCopyWith<$Res>  {
  factory $HostEnvelopeCopyWith(HostEnvelope value, $Res Function(HostEnvelope) _then) = _$HostEnvelopeCopyWithImpl;
@useResult
$Res call({
 HostEnvelopeType type, String method, String? requestId, int? seq, Map<String, Object?> payload
});




}
/// @nodoc
class _$HostEnvelopeCopyWithImpl<$Res>
    implements $HostEnvelopeCopyWith<$Res> {
  _$HostEnvelopeCopyWithImpl(this._self, this._then);

  final HostEnvelope _self;
  final $Res Function(HostEnvelope) _then;

/// Create a copy of HostEnvelope
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? type = null,Object? method = null,Object? requestId = freezed,Object? seq = freezed,Object? payload = null,}) {
  return _then(HostEnvelope(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as HostEnvelopeType,method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,requestId: freezed == requestId ? _self.requestId : requestId // ignore: cast_nullable_to_non_nullable
as String?,seq: freezed == seq ? _self.seq : seq // ignore: cast_nullable_to_non_nullable
as int?,payload: null == payload ? _self.payload : payload // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}

}


/// Adds pattern-matching-related methods to [HostEnvelope].
extension HostEnvelopePatterns on HostEnvelope {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _HostEnvelope value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _HostEnvelope() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _HostEnvelope value)  $default,){
final _that = this;
switch (_that) {
case _HostEnvelope():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _HostEnvelope value)?  $default,){
final _that = this;
switch (_that) {
case _HostEnvelope() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( HostEnvelopeType type,  String method,  String? requestId,  int? seq,  Map<String, Object?> payload)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _HostEnvelope() when $default != null:
return $default(_that.type,_that.method,_that.requestId,_that.seq,_that.payload);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( HostEnvelopeType type,  String method,  String? requestId,  int? seq,  Map<String, Object?> payload)  $default,) {final _that = this;
switch (_that) {
case _HostEnvelope():
return $default(_that.type,_that.method,_that.requestId,_that.seq,_that.payload);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( HostEnvelopeType type,  String method,  String? requestId,  int? seq,  Map<String, Object?> payload)?  $default,) {final _that = this;
switch (_that) {
case _HostEnvelope() when $default != null:
return $default(_that.type,_that.method,_that.requestId,_that.seq,_that.payload);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _HostEnvelope implements HostEnvelope {
  const _HostEnvelope({required this.type, required this.method, this.requestId, this.seq,  Map<String, Object?> payload = const <String, Object?>{}}): _payload = payload;
  factory _HostEnvelope.fromJson(Map<String, dynamic> json) => _$HostEnvelopeFromJson(json);

@override final  HostEnvelopeType type;
@override final  String method;
@override final  String? requestId;
@override final  int? seq;
 final  Map<String, Object?> _payload;
@override@JsonKey() Map<String, Object?> get payload {
  if (_payload is EqualUnmodifiableMapView) return _payload;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_payload);
}


/// Create a copy of HostEnvelope
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$HostEnvelopeCopyWith<_HostEnvelope> get copyWith => __$HostEnvelopeCopyWithImpl<_HostEnvelope>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$HostEnvelopeToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _HostEnvelope&&(identical(other.type, type) || other.type == type)&&(identical(other.method, method) || other.method == method)&&(identical(other.requestId, requestId) || other.requestId == requestId)&&(identical(other.seq, seq) || other.seq == seq)&&const DeepCollectionEquality().equals(other.payload, _payload));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,type,method,requestId,seq,const DeepCollectionEquality().hash(_payload));
}

@override
String toString() {
    return 'HostEnvelope(type: $type, method: $method, requestId: $requestId, seq: $seq, payload: $payload)';
}


}

/// @nodoc
abstract mixin class _$HostEnvelopeCopyWith<$Res> implements $HostEnvelopeCopyWith<$Res> {
  factory _$HostEnvelopeCopyWith(_HostEnvelope value, $Res Function(_HostEnvelope) _then) = __$HostEnvelopeCopyWithImpl;
@override @useResult
$Res call({
 HostEnvelopeType type, String method, String? requestId, int? seq, Map<String, Object?> payload
});




}
/// @nodoc
class __$HostEnvelopeCopyWithImpl<$Res>
    implements _$HostEnvelopeCopyWith<$Res> {
  __$HostEnvelopeCopyWithImpl(this._self, this._then);

  final _HostEnvelope _self;
  final $Res Function(_HostEnvelope) _then;

/// Create a copy of HostEnvelope
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? type = null,Object? method = null,Object? requestId = freezed,Object? seq = freezed,Object? payload = null,}) {
  return _then(_HostEnvelope(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as HostEnvelopeType,method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,requestId: freezed == requestId ? _self.requestId : requestId // ignore: cast_nullable_to_non_nullable
as String?,seq: freezed == seq ? _self.seq : seq // ignore: cast_nullable_to_non_nullable
as int?,payload: null == payload ? _self._payload : payload // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}


}

// dart format on
