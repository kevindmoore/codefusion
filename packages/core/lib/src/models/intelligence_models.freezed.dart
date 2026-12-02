// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'intelligence_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$MemoryEntry {

 String get id; String? get projectId; MemoryScope get scope; String get title; String get content; String get source; int get version; DateTime get updatedAt;
/// Create a copy of MemoryEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MemoryEntryCopyWith<MemoryEntry> get copyWith => _$MemoryEntryCopyWithImpl<MemoryEntry>(this as MemoryEntry, _$identity);

  /// Serializes this MemoryEntry to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MemoryEntry;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MemoryEntry&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.projectId, _this.projectId) || other.projectId == _this.projectId)&&(identical(other.scope, _this.scope) || other.scope == _this.scope)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.content, _this.content) || other.content == _this.content)&&(identical(other.source, _this.source) || other.source == _this.source)&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MemoryEntry;
  return Object.hash(runtimeType,_this.id,_this.projectId,_this.scope,_this.title,_this.content,_this.source,_this.version,_this.updatedAt);
}

@override
String toString() {
  final _this = this as MemoryEntry;
  return 'MemoryEntry(id: ${_this.id}, projectId: ${_this.projectId}, scope: ${_this.scope}, title: ${_this.title}, content: ${_this.content}, source: ${_this.source}, version: ${_this.version}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $MemoryEntryCopyWith<$Res>  {
  factory $MemoryEntryCopyWith(MemoryEntry value, $Res Function(MemoryEntry) _then) = _$MemoryEntryCopyWithImpl;
@useResult
$Res call({
 String id, String? projectId, MemoryScope scope, String title, String content, String source, int version, DateTime updatedAt
});




}
/// @nodoc
class _$MemoryEntryCopyWithImpl<$Res>
    implements $MemoryEntryCopyWith<$Res> {
  _$MemoryEntryCopyWithImpl(this._self, this._then);

  final MemoryEntry _self;
  final $Res Function(MemoryEntry) _then;

/// Create a copy of MemoryEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? projectId = freezed,Object? scope = null,Object? title = null,Object? content = null,Object? source = null,Object? version = null,Object? updatedAt = null,}) {
  return _then(MemoryEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,projectId: freezed == projectId ? _self.projectId : projectId // ignore: cast_nullable_to_non_nullable
as String?,scope: null == scope ? _self.scope : scope // ignore: cast_nullable_to_non_nullable
as MemoryScope,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as int,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [MemoryEntry].
extension MemoryEntryPatterns on MemoryEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MemoryEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MemoryEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MemoryEntry value)  $default,){
final _that = this;
switch (_that) {
case _MemoryEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MemoryEntry value)?  $default,){
final _that = this;
switch (_that) {
case _MemoryEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? projectId,  MemoryScope scope,  String title,  String content,  String source,  int version,  DateTime updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MemoryEntry() when $default != null:
return $default(_that.id,_that.projectId,_that.scope,_that.title,_that.content,_that.source,_that.version,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? projectId,  MemoryScope scope,  String title,  String content,  String source,  int version,  DateTime updatedAt)  $default,) {final _that = this;
switch (_that) {
case _MemoryEntry():
return $default(_that.id,_that.projectId,_that.scope,_that.title,_that.content,_that.source,_that.version,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? projectId,  MemoryScope scope,  String title,  String content,  String source,  int version,  DateTime updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _MemoryEntry() when $default != null:
return $default(_that.id,_that.projectId,_that.scope,_that.title,_that.content,_that.source,_that.version,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MemoryEntry implements MemoryEntry {
  const _MemoryEntry({required this.id, this.projectId, required this.scope, required this.title, required this.content, required this.source, this.version = 1, required this.updatedAt});
  factory _MemoryEntry.fromJson(Map<String, dynamic> json) => _$MemoryEntryFromJson(json);

@override final  String id;
@override final  String? projectId;
@override final  MemoryScope scope;
@override final  String title;
@override final  String content;
@override final  String source;
@override@JsonKey() final  int version;
@override final  DateTime updatedAt;

/// Create a copy of MemoryEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MemoryEntryCopyWith<_MemoryEntry> get copyWith => __$MemoryEntryCopyWithImpl<_MemoryEntry>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MemoryEntryToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MemoryEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.projectId, projectId) || other.projectId == projectId)&&(identical(other.scope, scope) || other.scope == scope)&&(identical(other.title, title) || other.title == title)&&(identical(other.content, content) || other.content == content)&&(identical(other.source, source) || other.source == source)&&(identical(other.version, version) || other.version == version)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,projectId,scope,title,content,source,version,updatedAt);
}

@override
String toString() {
    return 'MemoryEntry(id: $id, projectId: $projectId, scope: $scope, title: $title, content: $content, source: $source, version: $version, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$MemoryEntryCopyWith<$Res> implements $MemoryEntryCopyWith<$Res> {
  factory _$MemoryEntryCopyWith(_MemoryEntry value, $Res Function(_MemoryEntry) _then) = __$MemoryEntryCopyWithImpl;
@override @useResult
$Res call({
 String id, String? projectId, MemoryScope scope, String title, String content, String source, int version, DateTime updatedAt
});




}
/// @nodoc
class __$MemoryEntryCopyWithImpl<$Res>
    implements _$MemoryEntryCopyWith<$Res> {
  __$MemoryEntryCopyWithImpl(this._self, this._then);

  final _MemoryEntry _self;
  final $Res Function(_MemoryEntry) _then;

/// Create a copy of MemoryEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? projectId = freezed,Object? scope = null,Object? title = null,Object? content = null,Object? source = null,Object? version = null,Object? updatedAt = null,}) {
  return _then(_MemoryEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,projectId: freezed == projectId ? _self.projectId : projectId // ignore: cast_nullable_to_non_nullable
as String?,scope: null == scope ? _self.scope : scope // ignore: cast_nullable_to_non_nullable
as MemoryScope,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as int,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$ProviderIntelligenceCapability {

 ProviderKind get provider; bool get supportsFullIntegration; bool get supportsWrappedContext; String get note;
/// Create a copy of ProviderIntelligenceCapability
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProviderIntelligenceCapabilityCopyWith<ProviderIntelligenceCapability> get copyWith => _$ProviderIntelligenceCapabilityCopyWithImpl<ProviderIntelligenceCapability>(this as ProviderIntelligenceCapability, _$identity);

  /// Serializes this ProviderIntelligenceCapability to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ProviderIntelligenceCapability;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProviderIntelligenceCapability&&(identical(other.provider, _this.provider) || other.provider == _this.provider)&&(identical(other.supportsFullIntegration, _this.supportsFullIntegration) || other.supportsFullIntegration == _this.supportsFullIntegration)&&(identical(other.supportsWrappedContext, _this.supportsWrappedContext) || other.supportsWrappedContext == _this.supportsWrappedContext)&&(identical(other.note, _this.note) || other.note == _this.note));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ProviderIntelligenceCapability;
  return Object.hash(runtimeType,_this.provider,_this.supportsFullIntegration,_this.supportsWrappedContext,_this.note);
}

@override
String toString() {
  final _this = this as ProviderIntelligenceCapability;
  return 'ProviderIntelligenceCapability(provider: ${_this.provider}, supportsFullIntegration: ${_this.supportsFullIntegration}, supportsWrappedContext: ${_this.supportsWrappedContext}, note: ${_this.note})';
}


}

/// @nodoc
abstract mixin class $ProviderIntelligenceCapabilityCopyWith<$Res>  {
  factory $ProviderIntelligenceCapabilityCopyWith(ProviderIntelligenceCapability value, $Res Function(ProviderIntelligenceCapability) _then) = _$ProviderIntelligenceCapabilityCopyWithImpl;
@useResult
$Res call({
 ProviderKind provider, bool supportsFullIntegration, bool supportsWrappedContext, String note
});




}
/// @nodoc
class _$ProviderIntelligenceCapabilityCopyWithImpl<$Res>
    implements $ProviderIntelligenceCapabilityCopyWith<$Res> {
  _$ProviderIntelligenceCapabilityCopyWithImpl(this._self, this._then);

  final ProviderIntelligenceCapability _self;
  final $Res Function(ProviderIntelligenceCapability) _then;

/// Create a copy of ProviderIntelligenceCapability
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? provider = null,Object? supportsFullIntegration = null,Object? supportsWrappedContext = null,Object? note = null,}) {
  return _then(ProviderIntelligenceCapability(
provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as ProviderKind,supportsFullIntegration: null == supportsFullIntegration ? _self.supportsFullIntegration : supportsFullIntegration // ignore: cast_nullable_to_non_nullable
as bool,supportsWrappedContext: null == supportsWrappedContext ? _self.supportsWrappedContext : supportsWrappedContext // ignore: cast_nullable_to_non_nullable
as bool,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ProviderIntelligenceCapability].
extension ProviderIntelligenceCapabilityPatterns on ProviderIntelligenceCapability {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProviderIntelligenceCapability value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProviderIntelligenceCapability() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProviderIntelligenceCapability value)  $default,){
final _that = this;
switch (_that) {
case _ProviderIntelligenceCapability():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProviderIntelligenceCapability value)?  $default,){
final _that = this;
switch (_that) {
case _ProviderIntelligenceCapability() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ProviderKind provider,  bool supportsFullIntegration,  bool supportsWrappedContext,  String note)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProviderIntelligenceCapability() when $default != null:
return $default(_that.provider,_that.supportsFullIntegration,_that.supportsWrappedContext,_that.note);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ProviderKind provider,  bool supportsFullIntegration,  bool supportsWrappedContext,  String note)  $default,) {final _that = this;
switch (_that) {
case _ProviderIntelligenceCapability():
return $default(_that.provider,_that.supportsFullIntegration,_that.supportsWrappedContext,_that.note);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ProviderKind provider,  bool supportsFullIntegration,  bool supportsWrappedContext,  String note)?  $default,) {final _that = this;
switch (_that) {
case _ProviderIntelligenceCapability() when $default != null:
return $default(_that.provider,_that.supportsFullIntegration,_that.supportsWrappedContext,_that.note);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ProviderIntelligenceCapability implements ProviderIntelligenceCapability {
  const _ProviderIntelligenceCapability({required this.provider, required this.supportsFullIntegration, required this.supportsWrappedContext, required this.note});
  factory _ProviderIntelligenceCapability.fromJson(Map<String, dynamic> json) => _$ProviderIntelligenceCapabilityFromJson(json);

@override final  ProviderKind provider;
@override final  bool supportsFullIntegration;
@override final  bool supportsWrappedContext;
@override final  String note;

/// Create a copy of ProviderIntelligenceCapability
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProviderIntelligenceCapabilityCopyWith<_ProviderIntelligenceCapability> get copyWith => __$ProviderIntelligenceCapabilityCopyWithImpl<_ProviderIntelligenceCapability>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ProviderIntelligenceCapabilityToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProviderIntelligenceCapability&&(identical(other.provider, provider) || other.provider == provider)&&(identical(other.supportsFullIntegration, supportsFullIntegration) || other.supportsFullIntegration == supportsFullIntegration)&&(identical(other.supportsWrappedContext, supportsWrappedContext) || other.supportsWrappedContext == supportsWrappedContext)&&(identical(other.note, note) || other.note == note));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,provider,supportsFullIntegration,supportsWrappedContext,note);
}

@override
String toString() {
    return 'ProviderIntelligenceCapability(provider: $provider, supportsFullIntegration: $supportsFullIntegration, supportsWrappedContext: $supportsWrappedContext, note: $note)';
}


}

/// @nodoc
abstract mixin class _$ProviderIntelligenceCapabilityCopyWith<$Res> implements $ProviderIntelligenceCapabilityCopyWith<$Res> {
  factory _$ProviderIntelligenceCapabilityCopyWith(_ProviderIntelligenceCapability value, $Res Function(_ProviderIntelligenceCapability) _then) = __$ProviderIntelligenceCapabilityCopyWithImpl;
@override @useResult
$Res call({
 ProviderKind provider, bool supportsFullIntegration, bool supportsWrappedContext, String note
});




}
/// @nodoc
class __$ProviderIntelligenceCapabilityCopyWithImpl<$Res>
    implements _$ProviderIntelligenceCapabilityCopyWith<$Res> {
  __$ProviderIntelligenceCapabilityCopyWithImpl(this._self, this._then);

  final _ProviderIntelligenceCapability _self;
  final $Res Function(_ProviderIntelligenceCapability) _then;

/// Create a copy of ProviderIntelligenceCapability
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? provider = null,Object? supportsFullIntegration = null,Object? supportsWrappedContext = null,Object? note = null,}) {
  return _then(_ProviderIntelligenceCapability(
provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as ProviderKind,supportsFullIntegration: null == supportsFullIntegration ? _self.supportsFullIntegration : supportsFullIntegration // ignore: cast_nullable_to_non_nullable
as bool,supportsWrappedContext: null == supportsWrappedContext ? _self.supportsWrappedContext : supportsWrappedContext // ignore: cast_nullable_to_non_nullable
as bool,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$IntelligenceStatus {

 String get frameworkId; bool get isInstalled; bool get isEnabled; String? get version; IntelligenceMode get mode; List<ProviderIntelligenceCapability> get capabilities;
/// Create a copy of IntelligenceStatus
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$IntelligenceStatusCopyWith<IntelligenceStatus> get copyWith => _$IntelligenceStatusCopyWithImpl<IntelligenceStatus>(this as IntelligenceStatus, _$identity);

  /// Serializes this IntelligenceStatus to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as IntelligenceStatus;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is IntelligenceStatus&&(identical(other.frameworkId, _this.frameworkId) || other.frameworkId == _this.frameworkId)&&(identical(other.isInstalled, _this.isInstalled) || other.isInstalled == _this.isInstalled)&&(identical(other.isEnabled, _this.isEnabled) || other.isEnabled == _this.isEnabled)&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.mode, _this.mode) || other.mode == _this.mode)&&const DeepCollectionEquality().equals(other.capabilities, _this.capabilities));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as IntelligenceStatus;
  return Object.hash(runtimeType,_this.frameworkId,_this.isInstalled,_this.isEnabled,_this.version,_this.mode,const DeepCollectionEquality().hash(_this.capabilities));
}

@override
String toString() {
  final _this = this as IntelligenceStatus;
  return 'IntelligenceStatus(frameworkId: ${_this.frameworkId}, isInstalled: ${_this.isInstalled}, isEnabled: ${_this.isEnabled}, version: ${_this.version}, mode: ${_this.mode}, capabilities: ${_this.capabilities})';
}


}

/// @nodoc
abstract mixin class $IntelligenceStatusCopyWith<$Res>  {
  factory $IntelligenceStatusCopyWith(IntelligenceStatus value, $Res Function(IntelligenceStatus) _then) = _$IntelligenceStatusCopyWithImpl;
@useResult
$Res call({
 String frameworkId, bool isInstalled, bool isEnabled, String? version, IntelligenceMode mode, List<ProviderIntelligenceCapability> capabilities
});




}
/// @nodoc
class _$IntelligenceStatusCopyWithImpl<$Res>
    implements $IntelligenceStatusCopyWith<$Res> {
  _$IntelligenceStatusCopyWithImpl(this._self, this._then);

  final IntelligenceStatus _self;
  final $Res Function(IntelligenceStatus) _then;

/// Create a copy of IntelligenceStatus
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? frameworkId = null,Object? isInstalled = null,Object? isEnabled = null,Object? version = freezed,Object? mode = null,Object? capabilities = null,}) {
  return _then(IntelligenceStatus(
frameworkId: null == frameworkId ? _self.frameworkId : frameworkId // ignore: cast_nullable_to_non_nullable
as String,isInstalled: null == isInstalled ? _self.isInstalled : isInstalled // ignore: cast_nullable_to_non_nullable
as bool,isEnabled: null == isEnabled ? _self.isEnabled : isEnabled // ignore: cast_nullable_to_non_nullable
as bool,version: freezed == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String?,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as IntelligenceMode,capabilities: null == capabilities ? _self.capabilities : capabilities // ignore: cast_nullable_to_non_nullable
as List<ProviderIntelligenceCapability>,
  ));
}

}


/// Adds pattern-matching-related methods to [IntelligenceStatus].
extension IntelligenceStatusPatterns on IntelligenceStatus {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _IntelligenceStatus value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _IntelligenceStatus() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _IntelligenceStatus value)  $default,){
final _that = this;
switch (_that) {
case _IntelligenceStatus():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _IntelligenceStatus value)?  $default,){
final _that = this;
switch (_that) {
case _IntelligenceStatus() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String frameworkId,  bool isInstalled,  bool isEnabled,  String? version,  IntelligenceMode mode,  List<ProviderIntelligenceCapability> capabilities)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _IntelligenceStatus() when $default != null:
return $default(_that.frameworkId,_that.isInstalled,_that.isEnabled,_that.version,_that.mode,_that.capabilities);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String frameworkId,  bool isInstalled,  bool isEnabled,  String? version,  IntelligenceMode mode,  List<ProviderIntelligenceCapability> capabilities)  $default,) {final _that = this;
switch (_that) {
case _IntelligenceStatus():
return $default(_that.frameworkId,_that.isInstalled,_that.isEnabled,_that.version,_that.mode,_that.capabilities);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String frameworkId,  bool isInstalled,  bool isEnabled,  String? version,  IntelligenceMode mode,  List<ProviderIntelligenceCapability> capabilities)?  $default,) {final _that = this;
switch (_that) {
case _IntelligenceStatus() when $default != null:
return $default(_that.frameworkId,_that.isInstalled,_that.isEnabled,_that.version,_that.mode,_that.capabilities);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _IntelligenceStatus implements IntelligenceStatus {
  const _IntelligenceStatus({required this.frameworkId, required this.isInstalled, required this.isEnabled, this.version, this.mode = IntelligenceMode.standard,  List<ProviderIntelligenceCapability> capabilities = const <ProviderIntelligenceCapability>[]}): _capabilities = capabilities;
  factory _IntelligenceStatus.fromJson(Map<String, dynamic> json) => _$IntelligenceStatusFromJson(json);

@override final  String frameworkId;
@override final  bool isInstalled;
@override final  bool isEnabled;
@override final  String? version;
@override@JsonKey() final  IntelligenceMode mode;
 final  List<ProviderIntelligenceCapability> _capabilities;
@override@JsonKey() List<ProviderIntelligenceCapability> get capabilities {
  if (_capabilities is EqualUnmodifiableListView) return _capabilities;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_capabilities);
}


/// Create a copy of IntelligenceStatus
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$IntelligenceStatusCopyWith<_IntelligenceStatus> get copyWith => __$IntelligenceStatusCopyWithImpl<_IntelligenceStatus>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$IntelligenceStatusToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _IntelligenceStatus&&(identical(other.frameworkId, frameworkId) || other.frameworkId == frameworkId)&&(identical(other.isInstalled, isInstalled) || other.isInstalled == isInstalled)&&(identical(other.isEnabled, isEnabled) || other.isEnabled == isEnabled)&&(identical(other.version, version) || other.version == version)&&(identical(other.mode, mode) || other.mode == mode)&&const DeepCollectionEquality().equals(other.capabilities, _capabilities));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,frameworkId,isInstalled,isEnabled,version,mode,const DeepCollectionEquality().hash(_capabilities));
}

@override
String toString() {
    return 'IntelligenceStatus(frameworkId: $frameworkId, isInstalled: $isInstalled, isEnabled: $isEnabled, version: $version, mode: $mode, capabilities: $capabilities)';
}


}

/// @nodoc
abstract mixin class _$IntelligenceStatusCopyWith<$Res> implements $IntelligenceStatusCopyWith<$Res> {
  factory _$IntelligenceStatusCopyWith(_IntelligenceStatus value, $Res Function(_IntelligenceStatus) _then) = __$IntelligenceStatusCopyWithImpl;
@override @useResult
$Res call({
 String frameworkId, bool isInstalled, bool isEnabled, String? version, IntelligenceMode mode, List<ProviderIntelligenceCapability> capabilities
});




}
/// @nodoc
class __$IntelligenceStatusCopyWithImpl<$Res>
    implements _$IntelligenceStatusCopyWith<$Res> {
  __$IntelligenceStatusCopyWithImpl(this._self, this._then);

  final _IntelligenceStatus _self;
  final $Res Function(_IntelligenceStatus) _then;

/// Create a copy of IntelligenceStatus
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? frameworkId = null,Object? isInstalled = null,Object? isEnabled = null,Object? version = freezed,Object? mode = null,Object? capabilities = null,}) {
  return _then(_IntelligenceStatus(
frameworkId: null == frameworkId ? _self.frameworkId : frameworkId // ignore: cast_nullable_to_non_nullable
as String,isInstalled: null == isInstalled ? _self.isInstalled : isInstalled // ignore: cast_nullable_to_non_nullable
as bool,isEnabled: null == isEnabled ? _self.isEnabled : isEnabled // ignore: cast_nullable_to_non_nullable
as bool,version: freezed == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String?,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as IntelligenceMode,capabilities: null == capabilities ? _self._capabilities : capabilities // ignore: cast_nullable_to_non_nullable
as List<ProviderIntelligenceCapability>,
  ));
}


}

// dart format on
