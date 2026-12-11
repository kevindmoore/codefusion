// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'setup_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$SetupItem {

 String get id; String get name; SetupItemKind get kind; SetupItemState get state;/// Where the executable (or server) was found.
 String? get location; String? get version;/// Why the row isn't ready, or what was found (e.g. the server's models).
 String? get detail;/// The vendor's install or download page.
 String get docsUrl;/// For a provider: the provider kind name it backs (`claudeCode`, …).
 String? get provider;/// The command the Host would run to install it ([HostMethods.setupInstall]),
/// shown to the user first; `null` when it can't install it here.
 String? get installCommand;
/// Create a copy of SetupItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SetupItemCopyWith<SetupItem> get copyWith => _$SetupItemCopyWithImpl<SetupItem>(this as SetupItem, _$identity);

  /// Serializes this SetupItem to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SetupItem;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SetupItem&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.state, _this.state) || other.state == _this.state)&&(identical(other.location, _this.location) || other.location == _this.location)&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.detail, _this.detail) || other.detail == _this.detail)&&(identical(other.docsUrl, _this.docsUrl) || other.docsUrl == _this.docsUrl)&&(identical(other.provider, _this.provider) || other.provider == _this.provider)&&(identical(other.installCommand, _this.installCommand) || other.installCommand == _this.installCommand));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SetupItem;
  return Object.hash(runtimeType,_this.id,_this.name,_this.kind,_this.state,_this.location,_this.version,_this.detail,_this.docsUrl,_this.provider,_this.installCommand);
}

@override
String toString() {
  final _this = this as SetupItem;
  return 'SetupItem(id: ${_this.id}, name: ${_this.name}, kind: ${_this.kind}, state: ${_this.state}, location: ${_this.location}, version: ${_this.version}, detail: ${_this.detail}, docsUrl: ${_this.docsUrl}, provider: ${_this.provider}, installCommand: ${_this.installCommand})';
}


}

/// @nodoc
abstract mixin class $SetupItemCopyWith<$Res>  {
  factory $SetupItemCopyWith(SetupItem value, $Res Function(SetupItem) _then) = _$SetupItemCopyWithImpl;
@useResult
$Res call({
 String id, String name, SetupItemKind kind, SetupItemState state, String? location, String? version, String? detail, String docsUrl, String? provider, String? installCommand
});




}
/// @nodoc
class _$SetupItemCopyWithImpl<$Res>
    implements $SetupItemCopyWith<$Res> {
  _$SetupItemCopyWithImpl(this._self, this._then);

  final SetupItem _self;
  final $Res Function(SetupItem) _then;

/// Create a copy of SetupItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? kind = null,Object? state = null,Object? location = freezed,Object? version = freezed,Object? detail = freezed,Object? docsUrl = null,Object? provider = freezed,Object? installCommand = freezed,}) {
  return _then(SetupItem(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as SetupItemKind,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as SetupItemState,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,version: freezed == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String?,detail: freezed == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String?,docsUrl: null == docsUrl ? _self.docsUrl : docsUrl // ignore: cast_nullable_to_non_nullable
as String,provider: freezed == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as String?,installCommand: freezed == installCommand ? _self.installCommand : installCommand // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [SetupItem].
extension SetupItemPatterns on SetupItem {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SetupItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SetupItem() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SetupItem value)  $default,){
final _that = this;
switch (_that) {
case _SetupItem():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SetupItem value)?  $default,){
final _that = this;
switch (_that) {
case _SetupItem() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  SetupItemKind kind,  SetupItemState state,  String? location,  String? version,  String? detail,  String docsUrl,  String? provider,  String? installCommand)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SetupItem() when $default != null:
return $default(_that.id,_that.name,_that.kind,_that.state,_that.location,_that.version,_that.detail,_that.docsUrl,_that.provider,_that.installCommand);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  SetupItemKind kind,  SetupItemState state,  String? location,  String? version,  String? detail,  String docsUrl,  String? provider,  String? installCommand)  $default,) {final _that = this;
switch (_that) {
case _SetupItem():
return $default(_that.id,_that.name,_that.kind,_that.state,_that.location,_that.version,_that.detail,_that.docsUrl,_that.provider,_that.installCommand);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  SetupItemKind kind,  SetupItemState state,  String? location,  String? version,  String? detail,  String docsUrl,  String? provider,  String? installCommand)?  $default,) {final _that = this;
switch (_that) {
case _SetupItem() when $default != null:
return $default(_that.id,_that.name,_that.kind,_that.state,_that.location,_that.version,_that.detail,_that.docsUrl,_that.provider,_that.installCommand);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SetupItem implements SetupItem {
  const _SetupItem({required this.id, required this.name, required this.kind, required this.state, this.location, this.version, this.detail, required this.docsUrl, this.provider, this.installCommand});
  factory _SetupItem.fromJson(Map<String, dynamic> json) => _$SetupItemFromJson(json);

@override final  String id;
@override final  String name;
@override final  SetupItemKind kind;
@override final  SetupItemState state;
/// Where the executable (or server) was found.
@override final  String? location;
@override final  String? version;
/// Why the row isn't ready, or what was found (e.g. the server's models).
@override final  String? detail;
/// The vendor's install or download page.
@override final  String docsUrl;
/// For a provider: the provider kind name it backs (`claudeCode`, …).
@override final  String? provider;
/// The command the Host would run to install it ([HostMethods.setupInstall]),
/// shown to the user first; `null` when it can't install it here.
@override final  String? installCommand;

/// Create a copy of SetupItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SetupItemCopyWith<_SetupItem> get copyWith => __$SetupItemCopyWithImpl<_SetupItem>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SetupItemToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SetupItem&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.state, state) || other.state == state)&&(identical(other.location, location) || other.location == location)&&(identical(other.version, version) || other.version == version)&&(identical(other.detail, detail) || other.detail == detail)&&(identical(other.docsUrl, docsUrl) || other.docsUrl == docsUrl)&&(identical(other.provider, provider) || other.provider == provider)&&(identical(other.installCommand, installCommand) || other.installCommand == installCommand));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,kind,state,location,version,detail,docsUrl,provider,installCommand);
}

@override
String toString() {
    return 'SetupItem(id: $id, name: $name, kind: $kind, state: $state, location: $location, version: $version, detail: $detail, docsUrl: $docsUrl, provider: $provider, installCommand: $installCommand)';
}


}

/// @nodoc
abstract mixin class _$SetupItemCopyWith<$Res> implements $SetupItemCopyWith<$Res> {
  factory _$SetupItemCopyWith(_SetupItem value, $Res Function(_SetupItem) _then) = __$SetupItemCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, SetupItemKind kind, SetupItemState state, String? location, String? version, String? detail, String docsUrl, String? provider, String? installCommand
});




}
/// @nodoc
class __$SetupItemCopyWithImpl<$Res>
    implements _$SetupItemCopyWith<$Res> {
  __$SetupItemCopyWithImpl(this._self, this._then);

  final _SetupItem _self;
  final $Res Function(_SetupItem) _then;

/// Create a copy of SetupItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? kind = null,Object? state = null,Object? location = freezed,Object? version = freezed,Object? detail = freezed,Object? docsUrl = null,Object? provider = freezed,Object? installCommand = freezed,}) {
  return _then(_SetupItem(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as SetupItemKind,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as SetupItemState,location: freezed == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String?,version: freezed == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String?,detail: freezed == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String?,docsUrl: null == docsUrl ? _self.docsUrl : docsUrl // ignore: cast_nullable_to_non_nullable
as String,provider: freezed == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as String?,installCommand: freezed == installCommand ? _self.installCommand : installCommand // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
