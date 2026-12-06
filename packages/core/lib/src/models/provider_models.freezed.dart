// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'provider_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ProviderCapabilities {

 ProviderKind get kind; String get displayName; bool get supportsResume; bool get supportsStreamingTools; bool get supportsInteractivePermissions; bool get supportsCancel; bool get usesLocalSubscription;
/// Create a copy of ProviderCapabilities
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProviderCapabilitiesCopyWith<ProviderCapabilities> get copyWith => _$ProviderCapabilitiesCopyWithImpl<ProviderCapabilities>(this as ProviderCapabilities, _$identity);

  /// Serializes this ProviderCapabilities to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ProviderCapabilities;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProviderCapabilities&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.supportsResume, _this.supportsResume) || other.supportsResume == _this.supportsResume)&&(identical(other.supportsStreamingTools, _this.supportsStreamingTools) || other.supportsStreamingTools == _this.supportsStreamingTools)&&(identical(other.supportsInteractivePermissions, _this.supportsInteractivePermissions) || other.supportsInteractivePermissions == _this.supportsInteractivePermissions)&&(identical(other.supportsCancel, _this.supportsCancel) || other.supportsCancel == _this.supportsCancel)&&(identical(other.usesLocalSubscription, _this.usesLocalSubscription) || other.usesLocalSubscription == _this.usesLocalSubscription));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ProviderCapabilities;
  return Object.hash(runtimeType,_this.kind,_this.displayName,_this.supportsResume,_this.supportsStreamingTools,_this.supportsInteractivePermissions,_this.supportsCancel,_this.usesLocalSubscription);
}

@override
String toString() {
  final _this = this as ProviderCapabilities;
  return 'ProviderCapabilities(kind: ${_this.kind}, displayName: ${_this.displayName}, supportsResume: ${_this.supportsResume}, supportsStreamingTools: ${_this.supportsStreamingTools}, supportsInteractivePermissions: ${_this.supportsInteractivePermissions}, supportsCancel: ${_this.supportsCancel}, usesLocalSubscription: ${_this.usesLocalSubscription})';
}


}

/// @nodoc
abstract mixin class $ProviderCapabilitiesCopyWith<$Res>  {
  factory $ProviderCapabilitiesCopyWith(ProviderCapabilities value, $Res Function(ProviderCapabilities) _then) = _$ProviderCapabilitiesCopyWithImpl;
@useResult
$Res call({
 ProviderKind kind, String displayName, bool supportsResume, bool supportsStreamingTools, bool supportsInteractivePermissions, bool supportsCancel, bool usesLocalSubscription
});




}
/// @nodoc
class _$ProviderCapabilitiesCopyWithImpl<$Res>
    implements $ProviderCapabilitiesCopyWith<$Res> {
  _$ProviderCapabilitiesCopyWithImpl(this._self, this._then);

  final ProviderCapabilities _self;
  final $Res Function(ProviderCapabilities) _then;

/// Create a copy of ProviderCapabilities
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? displayName = null,Object? supportsResume = null,Object? supportsStreamingTools = null,Object? supportsInteractivePermissions = null,Object? supportsCancel = null,Object? usesLocalSubscription = null,}) {
  return _then(ProviderCapabilities(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ProviderKind,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,supportsResume: null == supportsResume ? _self.supportsResume : supportsResume // ignore: cast_nullable_to_non_nullable
as bool,supportsStreamingTools: null == supportsStreamingTools ? _self.supportsStreamingTools : supportsStreamingTools // ignore: cast_nullable_to_non_nullable
as bool,supportsInteractivePermissions: null == supportsInteractivePermissions ? _self.supportsInteractivePermissions : supportsInteractivePermissions // ignore: cast_nullable_to_non_nullable
as bool,supportsCancel: null == supportsCancel ? _self.supportsCancel : supportsCancel // ignore: cast_nullable_to_non_nullable
as bool,usesLocalSubscription: null == usesLocalSubscription ? _self.usesLocalSubscription : usesLocalSubscription // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ProviderCapabilities].
extension ProviderCapabilitiesPatterns on ProviderCapabilities {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProviderCapabilities value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProviderCapabilities() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProviderCapabilities value)  $default,){
final _that = this;
switch (_that) {
case _ProviderCapabilities():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProviderCapabilities value)?  $default,){
final _that = this;
switch (_that) {
case _ProviderCapabilities() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ProviderKind kind,  String displayName,  bool supportsResume,  bool supportsStreamingTools,  bool supportsInteractivePermissions,  bool supportsCancel,  bool usesLocalSubscription)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProviderCapabilities() when $default != null:
return $default(_that.kind,_that.displayName,_that.supportsResume,_that.supportsStreamingTools,_that.supportsInteractivePermissions,_that.supportsCancel,_that.usesLocalSubscription);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ProviderKind kind,  String displayName,  bool supportsResume,  bool supportsStreamingTools,  bool supportsInteractivePermissions,  bool supportsCancel,  bool usesLocalSubscription)  $default,) {final _that = this;
switch (_that) {
case _ProviderCapabilities():
return $default(_that.kind,_that.displayName,_that.supportsResume,_that.supportsStreamingTools,_that.supportsInteractivePermissions,_that.supportsCancel,_that.usesLocalSubscription);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ProviderKind kind,  String displayName,  bool supportsResume,  bool supportsStreamingTools,  bool supportsInteractivePermissions,  bool supportsCancel,  bool usesLocalSubscription)?  $default,) {final _that = this;
switch (_that) {
case _ProviderCapabilities() when $default != null:
return $default(_that.kind,_that.displayName,_that.supportsResume,_that.supportsStreamingTools,_that.supportsInteractivePermissions,_that.supportsCancel,_that.usesLocalSubscription);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ProviderCapabilities implements ProviderCapabilities {
  const _ProviderCapabilities({required this.kind, required this.displayName, this.supportsResume = false, this.supportsStreamingTools = false, this.supportsInteractivePermissions = false, this.supportsCancel = false, this.usesLocalSubscription = false});
  factory _ProviderCapabilities.fromJson(Map<String, dynamic> json) => _$ProviderCapabilitiesFromJson(json);

@override final  ProviderKind kind;
@override final  String displayName;
@override@JsonKey() final  bool supportsResume;
@override@JsonKey() final  bool supportsStreamingTools;
@override@JsonKey() final  bool supportsInteractivePermissions;
@override@JsonKey() final  bool supportsCancel;
@override@JsonKey() final  bool usesLocalSubscription;

/// Create a copy of ProviderCapabilities
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProviderCapabilitiesCopyWith<_ProviderCapabilities> get copyWith => __$ProviderCapabilitiesCopyWithImpl<_ProviderCapabilities>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ProviderCapabilitiesToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProviderCapabilities&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.supportsResume, supportsResume) || other.supportsResume == supportsResume)&&(identical(other.supportsStreamingTools, supportsStreamingTools) || other.supportsStreamingTools == supportsStreamingTools)&&(identical(other.supportsInteractivePermissions, supportsInteractivePermissions) || other.supportsInteractivePermissions == supportsInteractivePermissions)&&(identical(other.supportsCancel, supportsCancel) || other.supportsCancel == supportsCancel)&&(identical(other.usesLocalSubscription, usesLocalSubscription) || other.usesLocalSubscription == usesLocalSubscription));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,kind,displayName,supportsResume,supportsStreamingTools,supportsInteractivePermissions,supportsCancel,usesLocalSubscription);
}

@override
String toString() {
    return 'ProviderCapabilities(kind: $kind, displayName: $displayName, supportsResume: $supportsResume, supportsStreamingTools: $supportsStreamingTools, supportsInteractivePermissions: $supportsInteractivePermissions, supportsCancel: $supportsCancel, usesLocalSubscription: $usesLocalSubscription)';
}


}

/// @nodoc
abstract mixin class _$ProviderCapabilitiesCopyWith<$Res> implements $ProviderCapabilitiesCopyWith<$Res> {
  factory _$ProviderCapabilitiesCopyWith(_ProviderCapabilities value, $Res Function(_ProviderCapabilities) _then) = __$ProviderCapabilitiesCopyWithImpl;
@override @useResult
$Res call({
 ProviderKind kind, String displayName, bool supportsResume, bool supportsStreamingTools, bool supportsInteractivePermissions, bool supportsCancel, bool usesLocalSubscription
});




}
/// @nodoc
class __$ProviderCapabilitiesCopyWithImpl<$Res>
    implements _$ProviderCapabilitiesCopyWith<$Res> {
  __$ProviderCapabilitiesCopyWithImpl(this._self, this._then);

  final _ProviderCapabilities _self;
  final $Res Function(_ProviderCapabilities) _then;

/// Create a copy of ProviderCapabilities
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? displayName = null,Object? supportsResume = null,Object? supportsStreamingTools = null,Object? supportsInteractivePermissions = null,Object? supportsCancel = null,Object? usesLocalSubscription = null,}) {
  return _then(_ProviderCapabilities(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as ProviderKind,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,supportsResume: null == supportsResume ? _self.supportsResume : supportsResume // ignore: cast_nullable_to_non_nullable
as bool,supportsStreamingTools: null == supportsStreamingTools ? _self.supportsStreamingTools : supportsStreamingTools // ignore: cast_nullable_to_non_nullable
as bool,supportsInteractivePermissions: null == supportsInteractivePermissions ? _self.supportsInteractivePermissions : supportsInteractivePermissions // ignore: cast_nullable_to_non_nullable
as bool,supportsCancel: null == supportsCancel ? _self.supportsCancel : supportsCancel // ignore: cast_nullable_to_non_nullable
as bool,usesLocalSubscription: null == usesLocalSubscription ? _self.usesLocalSubscription : usesLocalSubscription // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$ProviderSwitchContext {

 String get conversationId; ProviderKind get fromProvider; ProviderKind get toProvider; String get handoffPrompt; List<String> get modifiedFiles;
/// Create a copy of ProviderSwitchContext
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProviderSwitchContextCopyWith<ProviderSwitchContext> get copyWith => _$ProviderSwitchContextCopyWithImpl<ProviderSwitchContext>(this as ProviderSwitchContext, _$identity);

  /// Serializes this ProviderSwitchContext to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ProviderSwitchContext;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProviderSwitchContext&&(identical(other.conversationId, _this.conversationId) || other.conversationId == _this.conversationId)&&(identical(other.fromProvider, _this.fromProvider) || other.fromProvider == _this.fromProvider)&&(identical(other.toProvider, _this.toProvider) || other.toProvider == _this.toProvider)&&(identical(other.handoffPrompt, _this.handoffPrompt) || other.handoffPrompt == _this.handoffPrompt)&&const DeepCollectionEquality().equals(other.modifiedFiles, _this.modifiedFiles));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ProviderSwitchContext;
  return Object.hash(runtimeType,_this.conversationId,_this.fromProvider,_this.toProvider,_this.handoffPrompt,const DeepCollectionEquality().hash(_this.modifiedFiles));
}

@override
String toString() {
  final _this = this as ProviderSwitchContext;
  return 'ProviderSwitchContext(conversationId: ${_this.conversationId}, fromProvider: ${_this.fromProvider}, toProvider: ${_this.toProvider}, handoffPrompt: ${_this.handoffPrompt}, modifiedFiles: ${_this.modifiedFiles})';
}


}

/// @nodoc
abstract mixin class $ProviderSwitchContextCopyWith<$Res>  {
  factory $ProviderSwitchContextCopyWith(ProviderSwitchContext value, $Res Function(ProviderSwitchContext) _then) = _$ProviderSwitchContextCopyWithImpl;
@useResult
$Res call({
 String conversationId, ProviderKind fromProvider, ProviderKind toProvider, String handoffPrompt, List<String> modifiedFiles
});




}
/// @nodoc
class _$ProviderSwitchContextCopyWithImpl<$Res>
    implements $ProviderSwitchContextCopyWith<$Res> {
  _$ProviderSwitchContextCopyWithImpl(this._self, this._then);

  final ProviderSwitchContext _self;
  final $Res Function(ProviderSwitchContext) _then;

/// Create a copy of ProviderSwitchContext
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? conversationId = null,Object? fromProvider = null,Object? toProvider = null,Object? handoffPrompt = null,Object? modifiedFiles = null,}) {
  return _then(ProviderSwitchContext(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,fromProvider: null == fromProvider ? _self.fromProvider : fromProvider // ignore: cast_nullable_to_non_nullable
as ProviderKind,toProvider: null == toProvider ? _self.toProvider : toProvider // ignore: cast_nullable_to_non_nullable
as ProviderKind,handoffPrompt: null == handoffPrompt ? _self.handoffPrompt : handoffPrompt // ignore: cast_nullable_to_non_nullable
as String,modifiedFiles: null == modifiedFiles ? _self.modifiedFiles : modifiedFiles // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [ProviderSwitchContext].
extension ProviderSwitchContextPatterns on ProviderSwitchContext {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProviderSwitchContext value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProviderSwitchContext() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProviderSwitchContext value)  $default,){
final _that = this;
switch (_that) {
case _ProviderSwitchContext():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProviderSwitchContext value)?  $default,){
final _that = this;
switch (_that) {
case _ProviderSwitchContext() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String conversationId,  ProviderKind fromProvider,  ProviderKind toProvider,  String handoffPrompt,  List<String> modifiedFiles)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProviderSwitchContext() when $default != null:
return $default(_that.conversationId,_that.fromProvider,_that.toProvider,_that.handoffPrompt,_that.modifiedFiles);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String conversationId,  ProviderKind fromProvider,  ProviderKind toProvider,  String handoffPrompt,  List<String> modifiedFiles)  $default,) {final _that = this;
switch (_that) {
case _ProviderSwitchContext():
return $default(_that.conversationId,_that.fromProvider,_that.toProvider,_that.handoffPrompt,_that.modifiedFiles);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String conversationId,  ProviderKind fromProvider,  ProviderKind toProvider,  String handoffPrompt,  List<String> modifiedFiles)?  $default,) {final _that = this;
switch (_that) {
case _ProviderSwitchContext() when $default != null:
return $default(_that.conversationId,_that.fromProvider,_that.toProvider,_that.handoffPrompt,_that.modifiedFiles);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ProviderSwitchContext implements ProviderSwitchContext {
  const _ProviderSwitchContext({required this.conversationId, required this.fromProvider, required this.toProvider, required this.handoffPrompt,  List<String> modifiedFiles = const <String>[]}): _modifiedFiles = modifiedFiles;
  factory _ProviderSwitchContext.fromJson(Map<String, dynamic> json) => _$ProviderSwitchContextFromJson(json);

@override final  String conversationId;
@override final  ProviderKind fromProvider;
@override final  ProviderKind toProvider;
@override final  String handoffPrompt;
 final  List<String> _modifiedFiles;
@override@JsonKey() List<String> get modifiedFiles {
  if (_modifiedFiles is EqualUnmodifiableListView) return _modifiedFiles;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_modifiedFiles);
}


/// Create a copy of ProviderSwitchContext
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProviderSwitchContextCopyWith<_ProviderSwitchContext> get copyWith => __$ProviderSwitchContextCopyWithImpl<_ProviderSwitchContext>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ProviderSwitchContextToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProviderSwitchContext&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.fromProvider, fromProvider) || other.fromProvider == fromProvider)&&(identical(other.toProvider, toProvider) || other.toProvider == toProvider)&&(identical(other.handoffPrompt, handoffPrompt) || other.handoffPrompt == handoffPrompt)&&const DeepCollectionEquality().equals(other.modifiedFiles, _modifiedFiles));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,conversationId,fromProvider,toProvider,handoffPrompt,const DeepCollectionEquality().hash(_modifiedFiles));
}

@override
String toString() {
    return 'ProviderSwitchContext(conversationId: $conversationId, fromProvider: $fromProvider, toProvider: $toProvider, handoffPrompt: $handoffPrompt, modifiedFiles: $modifiedFiles)';
}


}

/// @nodoc
abstract mixin class _$ProviderSwitchContextCopyWith<$Res> implements $ProviderSwitchContextCopyWith<$Res> {
  factory _$ProviderSwitchContextCopyWith(_ProviderSwitchContext value, $Res Function(_ProviderSwitchContext) _then) = __$ProviderSwitchContextCopyWithImpl;
@override @useResult
$Res call({
 String conversationId, ProviderKind fromProvider, ProviderKind toProvider, String handoffPrompt, List<String> modifiedFiles
});




}
/// @nodoc
class __$ProviderSwitchContextCopyWithImpl<$Res>
    implements _$ProviderSwitchContextCopyWith<$Res> {
  __$ProviderSwitchContextCopyWithImpl(this._self, this._then);

  final _ProviderSwitchContext _self;
  final $Res Function(_ProviderSwitchContext) _then;

/// Create a copy of ProviderSwitchContext
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? conversationId = null,Object? fromProvider = null,Object? toProvider = null,Object? handoffPrompt = null,Object? modifiedFiles = null,}) {
  return _then(_ProviderSwitchContext(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,fromProvider: null == fromProvider ? _self.fromProvider : fromProvider // ignore: cast_nullable_to_non_nullable
as ProviderKind,toProvider: null == toProvider ? _self.toProvider : toProvider // ignore: cast_nullable_to_non_nullable
as ProviderKind,handoffPrompt: null == handoffPrompt ? _self.handoffPrompt : handoffPrompt // ignore: cast_nullable_to_non_nullable
as String,modifiedFiles: null == modifiedFiles ? _self._modifiedFiles : modifiedFiles // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$AgentEvent {

 String get conversationId; AgentEventKind get kind; String? get text; String? get nativeSessionId; String? get toolName; String? get toolInput; String? get requestId; String? get errorMessage;/// A [UsageSnapshot] as JSON, on [AgentEventKind.usage] events.
 Map<String, Object?>? get usage;
/// Create a copy of AgentEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AgentEventCopyWith<AgentEvent> get copyWith => _$AgentEventCopyWithImpl<AgentEvent>(this as AgentEvent, _$identity);

  /// Serializes this AgentEvent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as AgentEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AgentEvent&&(identical(other.conversationId, _this.conversationId) || other.conversationId == _this.conversationId)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.nativeSessionId, _this.nativeSessionId) || other.nativeSessionId == _this.nativeSessionId)&&(identical(other.toolName, _this.toolName) || other.toolName == _this.toolName)&&(identical(other.toolInput, _this.toolInput) || other.toolInput == _this.toolInput)&&(identical(other.requestId, _this.requestId) || other.requestId == _this.requestId)&&(identical(other.errorMessage, _this.errorMessage) || other.errorMessage == _this.errorMessage)&&const DeepCollectionEquality().equals(other.usage, _this.usage));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as AgentEvent;
  return Object.hash(runtimeType,_this.conversationId,_this.kind,_this.text,_this.nativeSessionId,_this.toolName,_this.toolInput,_this.requestId,_this.errorMessage,const DeepCollectionEquality().hash(_this.usage));
}

@override
String toString() {
  final _this = this as AgentEvent;
  return 'AgentEvent(conversationId: ${_this.conversationId}, kind: ${_this.kind}, text: ${_this.text}, nativeSessionId: ${_this.nativeSessionId}, toolName: ${_this.toolName}, toolInput: ${_this.toolInput}, requestId: ${_this.requestId}, errorMessage: ${_this.errorMessage}, usage: ${_this.usage})';
}


}

/// @nodoc
abstract mixin class $AgentEventCopyWith<$Res>  {
  factory $AgentEventCopyWith(AgentEvent value, $Res Function(AgentEvent) _then) = _$AgentEventCopyWithImpl;
@useResult
$Res call({
 String conversationId, AgentEventKind kind, String? text, String? nativeSessionId, String? toolName, String? toolInput, String? requestId, String? errorMessage, Map<String, Object?>? usage
});




}
/// @nodoc
class _$AgentEventCopyWithImpl<$Res>
    implements $AgentEventCopyWith<$Res> {
  _$AgentEventCopyWithImpl(this._self, this._then);

  final AgentEvent _self;
  final $Res Function(AgentEvent) _then;

/// Create a copy of AgentEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? conversationId = null,Object? kind = null,Object? text = freezed,Object? nativeSessionId = freezed,Object? toolName = freezed,Object? toolInput = freezed,Object? requestId = freezed,Object? errorMessage = freezed,Object? usage = freezed,}) {
  return _then(AgentEvent(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as AgentEventKind,text: freezed == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String?,nativeSessionId: freezed == nativeSessionId ? _self.nativeSessionId : nativeSessionId // ignore: cast_nullable_to_non_nullable
as String?,toolName: freezed == toolName ? _self.toolName : toolName // ignore: cast_nullable_to_non_nullable
as String?,toolInput: freezed == toolInput ? _self.toolInput : toolInput // ignore: cast_nullable_to_non_nullable
as String?,requestId: freezed == requestId ? _self.requestId : requestId // ignore: cast_nullable_to_non_nullable
as String?,errorMessage: freezed == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String?,usage: freezed == usage ? _self.usage : usage // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,
  ));
}

}


/// Adds pattern-matching-related methods to [AgentEvent].
extension AgentEventPatterns on AgentEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AgentEvent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AgentEvent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AgentEvent value)  $default,){
final _that = this;
switch (_that) {
case _AgentEvent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AgentEvent value)?  $default,){
final _that = this;
switch (_that) {
case _AgentEvent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String conversationId,  AgentEventKind kind,  String? text,  String? nativeSessionId,  String? toolName,  String? toolInput,  String? requestId,  String? errorMessage,  Map<String, Object?>? usage)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AgentEvent() when $default != null:
return $default(_that.conversationId,_that.kind,_that.text,_that.nativeSessionId,_that.toolName,_that.toolInput,_that.requestId,_that.errorMessage,_that.usage);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String conversationId,  AgentEventKind kind,  String? text,  String? nativeSessionId,  String? toolName,  String? toolInput,  String? requestId,  String? errorMessage,  Map<String, Object?>? usage)  $default,) {final _that = this;
switch (_that) {
case _AgentEvent():
return $default(_that.conversationId,_that.kind,_that.text,_that.nativeSessionId,_that.toolName,_that.toolInput,_that.requestId,_that.errorMessage,_that.usage);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String conversationId,  AgentEventKind kind,  String? text,  String? nativeSessionId,  String? toolName,  String? toolInput,  String? requestId,  String? errorMessage,  Map<String, Object?>? usage)?  $default,) {final _that = this;
switch (_that) {
case _AgentEvent() when $default != null:
return $default(_that.conversationId,_that.kind,_that.text,_that.nativeSessionId,_that.toolName,_that.toolInput,_that.requestId,_that.errorMessage,_that.usage);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AgentEvent implements AgentEvent {
  const _AgentEvent({required this.conversationId, required this.kind, this.text, this.nativeSessionId, this.toolName, this.toolInput, this.requestId, this.errorMessage,  Map<String, Object?>? usage}): _usage = usage;
  factory _AgentEvent.fromJson(Map<String, dynamic> json) => _$AgentEventFromJson(json);

@override final  String conversationId;
@override final  AgentEventKind kind;
@override final  String? text;
@override final  String? nativeSessionId;
@override final  String? toolName;
@override final  String? toolInput;
@override final  String? requestId;
@override final  String? errorMessage;
/// A [UsageSnapshot] as JSON, on [AgentEventKind.usage] events.
 final  Map<String, Object?>? _usage;
/// A [UsageSnapshot] as JSON, on [AgentEventKind.usage] events.
@override Map<String, Object?>? get usage {
  final value = _usage;
  if (value == null) return null;
  if (_usage is EqualUnmodifiableMapView) return _usage;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}


/// Create a copy of AgentEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AgentEventCopyWith<_AgentEvent> get copyWith => __$AgentEventCopyWithImpl<_AgentEvent>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AgentEventToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AgentEvent&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.text, text) || other.text == text)&&(identical(other.nativeSessionId, nativeSessionId) || other.nativeSessionId == nativeSessionId)&&(identical(other.toolName, toolName) || other.toolName == toolName)&&(identical(other.toolInput, toolInput) || other.toolInput == toolInput)&&(identical(other.requestId, requestId) || other.requestId == requestId)&&(identical(other.errorMessage, errorMessage) || other.errorMessage == errorMessage)&&const DeepCollectionEquality().equals(other.usage, _usage));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,conversationId,kind,text,nativeSessionId,toolName,toolInput,requestId,errorMessage,const DeepCollectionEquality().hash(_usage));
}

@override
String toString() {
    return 'AgentEvent(conversationId: $conversationId, kind: $kind, text: $text, nativeSessionId: $nativeSessionId, toolName: $toolName, toolInput: $toolInput, requestId: $requestId, errorMessage: $errorMessage, usage: $usage)';
}


}

/// @nodoc
abstract mixin class _$AgentEventCopyWith<$Res> implements $AgentEventCopyWith<$Res> {
  factory _$AgentEventCopyWith(_AgentEvent value, $Res Function(_AgentEvent) _then) = __$AgentEventCopyWithImpl;
@override @useResult
$Res call({
 String conversationId, AgentEventKind kind, String? text, String? nativeSessionId, String? toolName, String? toolInput, String? requestId, String? errorMessage, Map<String, Object?>? usage
});




}
/// @nodoc
class __$AgentEventCopyWithImpl<$Res>
    implements _$AgentEventCopyWith<$Res> {
  __$AgentEventCopyWithImpl(this._self, this._then);

  final _AgentEvent _self;
  final $Res Function(_AgentEvent) _then;

/// Create a copy of AgentEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? conversationId = null,Object? kind = null,Object? text = freezed,Object? nativeSessionId = freezed,Object? toolName = freezed,Object? toolInput = freezed,Object? requestId = freezed,Object? errorMessage = freezed,Object? usage = freezed,}) {
  return _then(_AgentEvent(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as AgentEventKind,text: freezed == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String?,nativeSessionId: freezed == nativeSessionId ? _self.nativeSessionId : nativeSessionId // ignore: cast_nullable_to_non_nullable
as String?,toolName: freezed == toolName ? _self.toolName : toolName // ignore: cast_nullable_to_non_nullable
as String?,toolInput: freezed == toolInput ? _self.toolInput : toolInput // ignore: cast_nullable_to_non_nullable
as String?,requestId: freezed == requestId ? _self.requestId : requestId // ignore: cast_nullable_to_non_nullable
as String?,errorMessage: freezed == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String?,usage: freezed == usage ? _self._usage : usage // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>?,
  ));
}


}

// dart format on
