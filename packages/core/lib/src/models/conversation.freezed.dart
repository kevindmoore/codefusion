// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'conversation.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Conversation {

 String get id; String get projectId; String get title; ProviderKind get provider; String? get model; String? get effort; String? get nativeSessionId; String? get worktreePath; ConversationStatus get status; bool get isHidden; bool get isArchived; bool get isPinned; bool get lifeosEnabled; DateTime get createdAt; DateTime get updatedAt;
/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConversationCopyWith<Conversation> get copyWith => _$ConversationCopyWithImpl<Conversation>(this as Conversation, _$identity);

  /// Serializes this Conversation to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Conversation;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Conversation&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.projectId, _this.projectId) || other.projectId == _this.projectId)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.provider, _this.provider) || other.provider == _this.provider)&&(identical(other.model, _this.model) || other.model == _this.model)&&(identical(other.effort, _this.effort) || other.effort == _this.effort)&&(identical(other.nativeSessionId, _this.nativeSessionId) || other.nativeSessionId == _this.nativeSessionId)&&(identical(other.worktreePath, _this.worktreePath) || other.worktreePath == _this.worktreePath)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.isHidden, _this.isHidden) || other.isHidden == _this.isHidden)&&(identical(other.isArchived, _this.isArchived) || other.isArchived == _this.isArchived)&&(identical(other.isPinned, _this.isPinned) || other.isPinned == _this.isPinned)&&(identical(other.lifeosEnabled, _this.lifeosEnabled) || other.lifeosEnabled == _this.lifeosEnabled)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Conversation;
  return Object.hash(runtimeType,_this.id,_this.projectId,_this.title,_this.provider,_this.model,_this.effort,_this.nativeSessionId,_this.worktreePath,_this.status,_this.isHidden,_this.isArchived,_this.isPinned,_this.lifeosEnabled,_this.createdAt,_this.updatedAt);
}

@override
String toString() {
  final _this = this as Conversation;
  return 'Conversation(id: ${_this.id}, projectId: ${_this.projectId}, title: ${_this.title}, provider: ${_this.provider}, model: ${_this.model}, effort: ${_this.effort}, nativeSessionId: ${_this.nativeSessionId}, worktreePath: ${_this.worktreePath}, status: ${_this.status}, isHidden: ${_this.isHidden}, isArchived: ${_this.isArchived}, isPinned: ${_this.isPinned}, lifeosEnabled: ${_this.lifeosEnabled}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $ConversationCopyWith<$Res>  {
  factory $ConversationCopyWith(Conversation value, $Res Function(Conversation) _then) = _$ConversationCopyWithImpl;
@useResult
$Res call({
 String id, String projectId, String title, ProviderKind provider, String? model, String? effort, String? nativeSessionId, String? worktreePath, ConversationStatus status, bool isHidden, bool isArchived, bool isPinned, bool lifeosEnabled, DateTime createdAt, DateTime updatedAt
});




}
/// @nodoc
class _$ConversationCopyWithImpl<$Res>
    implements $ConversationCopyWith<$Res> {
  _$ConversationCopyWithImpl(this._self, this._then);

  final Conversation _self;
  final $Res Function(Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? projectId = null,Object? title = null,Object? provider = null,Object? model = freezed,Object? effort = freezed,Object? nativeSessionId = freezed,Object? worktreePath = freezed,Object? status = null,Object? isHidden = null,Object? isArchived = null,Object? isPinned = null,Object? lifeosEnabled = null,Object? createdAt = null,Object? updatedAt = null,}) {
  return _then(Conversation(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,projectId: null == projectId ? _self.projectId : projectId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as ProviderKind,model: freezed == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String?,effort: freezed == effort ? _self.effort : effort // ignore: cast_nullable_to_non_nullable
as String?,nativeSessionId: freezed == nativeSessionId ? _self.nativeSessionId : nativeSessionId // ignore: cast_nullable_to_non_nullable
as String?,worktreePath: freezed == worktreePath ? _self.worktreePath : worktreePath // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ConversationStatus,isHidden: null == isHidden ? _self.isHidden : isHidden // ignore: cast_nullable_to_non_nullable
as bool,isArchived: null == isArchived ? _self.isArchived : isArchived // ignore: cast_nullable_to_non_nullable
as bool,isPinned: null == isPinned ? _self.isPinned : isPinned // ignore: cast_nullable_to_non_nullable
as bool,lifeosEnabled: null == lifeosEnabled ? _self.lifeosEnabled : lifeosEnabled // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [Conversation].
extension ConversationPatterns on Conversation {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Conversation value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Conversation value)  $default,){
final _that = this;
switch (_that) {
case _Conversation():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Conversation value)?  $default,){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String projectId,  String title,  ProviderKind provider,  String? model,  String? effort,  String? nativeSessionId,  String? worktreePath,  ConversationStatus status,  bool isHidden,  bool isArchived,  bool isPinned,  bool lifeosEnabled,  DateTime createdAt,  DateTime updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.id,_that.projectId,_that.title,_that.provider,_that.model,_that.effort,_that.nativeSessionId,_that.worktreePath,_that.status,_that.isHidden,_that.isArchived,_that.isPinned,_that.lifeosEnabled,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String projectId,  String title,  ProviderKind provider,  String? model,  String? effort,  String? nativeSessionId,  String? worktreePath,  ConversationStatus status,  bool isHidden,  bool isArchived,  bool isPinned,  bool lifeosEnabled,  DateTime createdAt,  DateTime updatedAt)  $default,) {final _that = this;
switch (_that) {
case _Conversation():
return $default(_that.id,_that.projectId,_that.title,_that.provider,_that.model,_that.effort,_that.nativeSessionId,_that.worktreePath,_that.status,_that.isHidden,_that.isArchived,_that.isPinned,_that.lifeosEnabled,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String projectId,  String title,  ProviderKind provider,  String? model,  String? effort,  String? nativeSessionId,  String? worktreePath,  ConversationStatus status,  bool isHidden,  bool isArchived,  bool isPinned,  bool lifeosEnabled,  DateTime createdAt,  DateTime updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.id,_that.projectId,_that.title,_that.provider,_that.model,_that.effort,_that.nativeSessionId,_that.worktreePath,_that.status,_that.isHidden,_that.isArchived,_that.isPinned,_that.lifeosEnabled,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Conversation implements Conversation {
  const _Conversation({required this.id, required this.projectId, required this.title, this.provider = ProviderKind.claudeCode, this.model, this.effort, this.nativeSessionId, this.worktreePath, this.status = ConversationStatus.idle, this.isHidden = false, this.isArchived = false, this.isPinned = false, this.lifeosEnabled = false, required this.createdAt, required this.updatedAt});
  factory _Conversation.fromJson(Map<String, dynamic> json) => _$ConversationFromJson(json);

@override final  String id;
@override final  String projectId;
@override final  String title;
@override@JsonKey() final  ProviderKind provider;
@override final  String? model;
@override final  String? effort;
@override final  String? nativeSessionId;
@override final  String? worktreePath;
@override@JsonKey() final  ConversationStatus status;
@override@JsonKey() final  bool isHidden;
@override@JsonKey() final  bool isArchived;
@override@JsonKey() final  bool isPinned;
@override@JsonKey() final  bool lifeosEnabled;
@override final  DateTime createdAt;
@override final  DateTime updatedAt;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConversationCopyWith<_Conversation> get copyWith => __$ConversationCopyWithImpl<_Conversation>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConversationToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Conversation&&(identical(other.id, id) || other.id == id)&&(identical(other.projectId, projectId) || other.projectId == projectId)&&(identical(other.title, title) || other.title == title)&&(identical(other.provider, provider) || other.provider == provider)&&(identical(other.model, model) || other.model == model)&&(identical(other.effort, effort) || other.effort == effort)&&(identical(other.nativeSessionId, nativeSessionId) || other.nativeSessionId == nativeSessionId)&&(identical(other.worktreePath, worktreePath) || other.worktreePath == worktreePath)&&(identical(other.status, status) || other.status == status)&&(identical(other.isHidden, isHidden) || other.isHidden == isHidden)&&(identical(other.isArchived, isArchived) || other.isArchived == isArchived)&&(identical(other.isPinned, isPinned) || other.isPinned == isPinned)&&(identical(other.lifeosEnabled, lifeosEnabled) || other.lifeosEnabled == lifeosEnabled)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,projectId,title,provider,model,effort,nativeSessionId,worktreePath,status,isHidden,isArchived,isPinned,lifeosEnabled,createdAt,updatedAt);
}

@override
String toString() {
    return 'Conversation(id: $id, projectId: $projectId, title: $title, provider: $provider, model: $model, effort: $effort, nativeSessionId: $nativeSessionId, worktreePath: $worktreePath, status: $status, isHidden: $isHidden, isArchived: $isArchived, isPinned: $isPinned, lifeosEnabled: $lifeosEnabled, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$ConversationCopyWith<$Res> implements $ConversationCopyWith<$Res> {
  factory _$ConversationCopyWith(_Conversation value, $Res Function(_Conversation) _then) = __$ConversationCopyWithImpl;
@override @useResult
$Res call({
 String id, String projectId, String title, ProviderKind provider, String? model, String? effort, String? nativeSessionId, String? worktreePath, ConversationStatus status, bool isHidden, bool isArchived, bool isPinned, bool lifeosEnabled, DateTime createdAt, DateTime updatedAt
});




}
/// @nodoc
class __$ConversationCopyWithImpl<$Res>
    implements _$ConversationCopyWith<$Res> {
  __$ConversationCopyWithImpl(this._self, this._then);

  final _Conversation _self;
  final $Res Function(_Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? projectId = null,Object? title = null,Object? provider = null,Object? model = freezed,Object? effort = freezed,Object? nativeSessionId = freezed,Object? worktreePath = freezed,Object? status = null,Object? isHidden = null,Object? isArchived = null,Object? isPinned = null,Object? lifeosEnabled = null,Object? createdAt = null,Object? updatedAt = null,}) {
  return _then(_Conversation(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,projectId: null == projectId ? _self.projectId : projectId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as ProviderKind,model: freezed == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String?,effort: freezed == effort ? _self.effort : effort // ignore: cast_nullable_to_non_nullable
as String?,nativeSessionId: freezed == nativeSessionId ? _self.nativeSessionId : nativeSessionId // ignore: cast_nullable_to_non_nullable
as String?,worktreePath: freezed == worktreePath ? _self.worktreePath : worktreePath // ignore: cast_nullable_to_non_nullable
as String?,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ConversationStatus,isHidden: null == isHidden ? _self.isHidden : isHidden // ignore: cast_nullable_to_non_nullable
as bool,isArchived: null == isArchived ? _self.isArchived : isArchived // ignore: cast_nullable_to_non_nullable
as bool,isPinned: null == isPinned ? _self.isPinned : isPinned // ignore: cast_nullable_to_non_nullable
as bool,lifeosEnabled: null == lifeosEnabled ? _self.lifeosEnabled : lifeosEnabled // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
