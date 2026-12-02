// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'connectivity_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$PairingOffer {

 int get version; String get serverId; String get hostEndpoint; String get daemonPublicKeyB64; DateTime get expiresAt;
/// Create a copy of PairingOffer
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PairingOfferCopyWith<PairingOffer> get copyWith => _$PairingOfferCopyWithImpl<PairingOffer>(this as PairingOffer, _$identity);

  /// Serializes this PairingOffer to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PairingOffer;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PairingOffer&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.serverId, _this.serverId) || other.serverId == _this.serverId)&&(identical(other.hostEndpoint, _this.hostEndpoint) || other.hostEndpoint == _this.hostEndpoint)&&(identical(other.daemonPublicKeyB64, _this.daemonPublicKeyB64) || other.daemonPublicKeyB64 == _this.daemonPublicKeyB64)&&(identical(other.expiresAt, _this.expiresAt) || other.expiresAt == _this.expiresAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PairingOffer;
  return Object.hash(runtimeType,_this.version,_this.serverId,_this.hostEndpoint,_this.daemonPublicKeyB64,_this.expiresAt);
}

@override
String toString() {
  final _this = this as PairingOffer;
  return 'PairingOffer(version: ${_this.version}, serverId: ${_this.serverId}, hostEndpoint: ${_this.hostEndpoint}, daemonPublicKeyB64: ${_this.daemonPublicKeyB64}, expiresAt: ${_this.expiresAt})';
}


}

/// @nodoc
abstract mixin class $PairingOfferCopyWith<$Res>  {
  factory $PairingOfferCopyWith(PairingOffer value, $Res Function(PairingOffer) _then) = _$PairingOfferCopyWithImpl;
@useResult
$Res call({
 int version, String serverId, String hostEndpoint, String daemonPublicKeyB64, DateTime expiresAt
});




}
/// @nodoc
class _$PairingOfferCopyWithImpl<$Res>
    implements $PairingOfferCopyWith<$Res> {
  _$PairingOfferCopyWithImpl(this._self, this._then);

  final PairingOffer _self;
  final $Res Function(PairingOffer) _then;

/// Create a copy of PairingOffer
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? version = null,Object? serverId = null,Object? hostEndpoint = null,Object? daemonPublicKeyB64 = null,Object? expiresAt = null,}) {
  return _then(PairingOffer(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as int,serverId: null == serverId ? _self.serverId : serverId // ignore: cast_nullable_to_non_nullable
as String,hostEndpoint: null == hostEndpoint ? _self.hostEndpoint : hostEndpoint // ignore: cast_nullable_to_non_nullable
as String,daemonPublicKeyB64: null == daemonPublicKeyB64 ? _self.daemonPublicKeyB64 : daemonPublicKeyB64 // ignore: cast_nullable_to_non_nullable
as String,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [PairingOffer].
extension PairingOfferPatterns on PairingOffer {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PairingOffer value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PairingOffer() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PairingOffer value)  $default,){
final _that = this;
switch (_that) {
case _PairingOffer():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PairingOffer value)?  $default,){
final _that = this;
switch (_that) {
case _PairingOffer() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int version,  String serverId,  String hostEndpoint,  String daemonPublicKeyB64,  DateTime expiresAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PairingOffer() when $default != null:
return $default(_that.version,_that.serverId,_that.hostEndpoint,_that.daemonPublicKeyB64,_that.expiresAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int version,  String serverId,  String hostEndpoint,  String daemonPublicKeyB64,  DateTime expiresAt)  $default,) {final _that = this;
switch (_that) {
case _PairingOffer():
return $default(_that.version,_that.serverId,_that.hostEndpoint,_that.daemonPublicKeyB64,_that.expiresAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int version,  String serverId,  String hostEndpoint,  String daemonPublicKeyB64,  DateTime expiresAt)?  $default,) {final _that = this;
switch (_that) {
case _PairingOffer() when $default != null:
return $default(_that.version,_that.serverId,_that.hostEndpoint,_that.daemonPublicKeyB64,_that.expiresAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PairingOffer implements PairingOffer {
  const _PairingOffer({this.version = 2, required this.serverId, required this.hostEndpoint, required this.daemonPublicKeyB64, required this.expiresAt});
  factory _PairingOffer.fromJson(Map<String, dynamic> json) => _$PairingOfferFromJson(json);

@override@JsonKey() final  int version;
@override final  String serverId;
@override final  String hostEndpoint;
@override final  String daemonPublicKeyB64;
@override final  DateTime expiresAt;

/// Create a copy of PairingOffer
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PairingOfferCopyWith<_PairingOffer> get copyWith => __$PairingOfferCopyWithImpl<_PairingOffer>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PairingOfferToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PairingOffer&&(identical(other.version, version) || other.version == version)&&(identical(other.serverId, serverId) || other.serverId == serverId)&&(identical(other.hostEndpoint, hostEndpoint) || other.hostEndpoint == hostEndpoint)&&(identical(other.daemonPublicKeyB64, daemonPublicKeyB64) || other.daemonPublicKeyB64 == daemonPublicKeyB64)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,version,serverId,hostEndpoint,daemonPublicKeyB64,expiresAt);
}

@override
String toString() {
    return 'PairingOffer(version: $version, serverId: $serverId, hostEndpoint: $hostEndpoint, daemonPublicKeyB64: $daemonPublicKeyB64, expiresAt: $expiresAt)';
}


}

/// @nodoc
abstract mixin class _$PairingOfferCopyWith<$Res> implements $PairingOfferCopyWith<$Res> {
  factory _$PairingOfferCopyWith(_PairingOffer value, $Res Function(_PairingOffer) _then) = __$PairingOfferCopyWithImpl;
@override @useResult
$Res call({
 int version, String serverId, String hostEndpoint, String daemonPublicKeyB64, DateTime expiresAt
});




}
/// @nodoc
class __$PairingOfferCopyWithImpl<$Res>
    implements _$PairingOfferCopyWith<$Res> {
  __$PairingOfferCopyWithImpl(this._self, this._then);

  final _PairingOffer _self;
  final $Res Function(_PairingOffer) _then;

/// Create a copy of PairingOffer
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? version = null,Object? serverId = null,Object? hostEndpoint = null,Object? daemonPublicKeyB64 = null,Object? expiresAt = null,}) {
  return _then(_PairingOffer(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as int,serverId: null == serverId ? _self.serverId : serverId // ignore: cast_nullable_to_non_nullable
as String,hostEndpoint: null == hostEndpoint ? _self.hostEndpoint : hostEndpoint // ignore: cast_nullable_to_non_nullable
as String,daemonPublicKeyB64: null == daemonPublicKeyB64 ? _self.daemonPublicKeyB64 : daemonPublicKeyB64 // ignore: cast_nullable_to_non_nullable
as String,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$PairedDevice {

 String get id; String get deviceName; String get publicKeyB64; DateTime get pairedAt; DateTime? get revokedAt;
/// Create a copy of PairedDevice
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PairedDeviceCopyWith<PairedDevice> get copyWith => _$PairedDeviceCopyWithImpl<PairedDevice>(this as PairedDevice, _$identity);

  /// Serializes this PairedDevice to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PairedDevice;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PairedDevice&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.deviceName, _this.deviceName) || other.deviceName == _this.deviceName)&&(identical(other.publicKeyB64, _this.publicKeyB64) || other.publicKeyB64 == _this.publicKeyB64)&&(identical(other.pairedAt, _this.pairedAt) || other.pairedAt == _this.pairedAt)&&(identical(other.revokedAt, _this.revokedAt) || other.revokedAt == _this.revokedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PairedDevice;
  return Object.hash(runtimeType,_this.id,_this.deviceName,_this.publicKeyB64,_this.pairedAt,_this.revokedAt);
}

@override
String toString() {
  final _this = this as PairedDevice;
  return 'PairedDevice(id: ${_this.id}, deviceName: ${_this.deviceName}, publicKeyB64: ${_this.publicKeyB64}, pairedAt: ${_this.pairedAt}, revokedAt: ${_this.revokedAt})';
}


}

/// @nodoc
abstract mixin class $PairedDeviceCopyWith<$Res>  {
  factory $PairedDeviceCopyWith(PairedDevice value, $Res Function(PairedDevice) _then) = _$PairedDeviceCopyWithImpl;
@useResult
$Res call({
 String id, String deviceName, String publicKeyB64, DateTime pairedAt, DateTime? revokedAt
});




}
/// @nodoc
class _$PairedDeviceCopyWithImpl<$Res>
    implements $PairedDeviceCopyWith<$Res> {
  _$PairedDeviceCopyWithImpl(this._self, this._then);

  final PairedDevice _self;
  final $Res Function(PairedDevice) _then;

/// Create a copy of PairedDevice
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? deviceName = null,Object? publicKeyB64 = null,Object? pairedAt = null,Object? revokedAt = freezed,}) {
  return _then(PairedDevice(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,deviceName: null == deviceName ? _self.deviceName : deviceName // ignore: cast_nullable_to_non_nullable
as String,publicKeyB64: null == publicKeyB64 ? _self.publicKeyB64 : publicKeyB64 // ignore: cast_nullable_to_non_nullable
as String,pairedAt: null == pairedAt ? _self.pairedAt : pairedAt // ignore: cast_nullable_to_non_nullable
as DateTime,revokedAt: freezed == revokedAt ? _self.revokedAt : revokedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [PairedDevice].
extension PairedDevicePatterns on PairedDevice {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PairedDevice value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PairedDevice() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PairedDevice value)  $default,){
final _that = this;
switch (_that) {
case _PairedDevice():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PairedDevice value)?  $default,){
final _that = this;
switch (_that) {
case _PairedDevice() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String deviceName,  String publicKeyB64,  DateTime pairedAt,  DateTime? revokedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PairedDevice() when $default != null:
return $default(_that.id,_that.deviceName,_that.publicKeyB64,_that.pairedAt,_that.revokedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String deviceName,  String publicKeyB64,  DateTime pairedAt,  DateTime? revokedAt)  $default,) {final _that = this;
switch (_that) {
case _PairedDevice():
return $default(_that.id,_that.deviceName,_that.publicKeyB64,_that.pairedAt,_that.revokedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String deviceName,  String publicKeyB64,  DateTime pairedAt,  DateTime? revokedAt)?  $default,) {final _that = this;
switch (_that) {
case _PairedDevice() when $default != null:
return $default(_that.id,_that.deviceName,_that.publicKeyB64,_that.pairedAt,_that.revokedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PairedDevice implements PairedDevice {
  const _PairedDevice({required this.id, required this.deviceName, required this.publicKeyB64, required this.pairedAt, this.revokedAt});
  factory _PairedDevice.fromJson(Map<String, dynamic> json) => _$PairedDeviceFromJson(json);

@override final  String id;
@override final  String deviceName;
@override final  String publicKeyB64;
@override final  DateTime pairedAt;
@override final  DateTime? revokedAt;

/// Create a copy of PairedDevice
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PairedDeviceCopyWith<_PairedDevice> get copyWith => __$PairedDeviceCopyWithImpl<_PairedDevice>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PairedDeviceToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PairedDevice&&(identical(other.id, id) || other.id == id)&&(identical(other.deviceName, deviceName) || other.deviceName == deviceName)&&(identical(other.publicKeyB64, publicKeyB64) || other.publicKeyB64 == publicKeyB64)&&(identical(other.pairedAt, pairedAt) || other.pairedAt == pairedAt)&&(identical(other.revokedAt, revokedAt) || other.revokedAt == revokedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,deviceName,publicKeyB64,pairedAt,revokedAt);
}

@override
String toString() {
    return 'PairedDevice(id: $id, deviceName: $deviceName, publicKeyB64: $publicKeyB64, pairedAt: $pairedAt, revokedAt: $revokedAt)';
}


}

/// @nodoc
abstract mixin class _$PairedDeviceCopyWith<$Res> implements $PairedDeviceCopyWith<$Res> {
  factory _$PairedDeviceCopyWith(_PairedDevice value, $Res Function(_PairedDevice) _then) = __$PairedDeviceCopyWithImpl;
@override @useResult
$Res call({
 String id, String deviceName, String publicKeyB64, DateTime pairedAt, DateTime? revokedAt
});




}
/// @nodoc
class __$PairedDeviceCopyWithImpl<$Res>
    implements _$PairedDeviceCopyWith<$Res> {
  __$PairedDeviceCopyWithImpl(this._self, this._then);

  final _PairedDevice _self;
  final $Res Function(_PairedDevice) _then;

/// Create a copy of PairedDevice
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? deviceName = null,Object? publicKeyB64 = null,Object? pairedAt = null,Object? revokedAt = freezed,}) {
  return _then(_PairedDevice(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,deviceName: null == deviceName ? _self.deviceName : deviceName // ignore: cast_nullable_to_non_nullable
as String,publicKeyB64: null == publicKeyB64 ? _self.publicKeyB64 : publicKeyB64 // ignore: cast_nullable_to_non_nullable
as String,pairedAt: null == pairedAt ? _self.pairedAt : pairedAt // ignore: cast_nullable_to_non_nullable
as DateTime,revokedAt: freezed == revokedAt ? _self.revokedAt : revokedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
