// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'project.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Project {

 String get id; String get name; String get rootPath; bool get isFavorite; bool get isCollapsed; bool get isArchived;/// Set aside for later: listed under the Later tab instead of Active.
 bool get isLater; String? get preferredProvider; String? get preferredModel; String? get preferredExternalEditor; DateTime get createdAt; DateTime get updatedAt;
/// Create a copy of Project
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProjectCopyWith<Project> get copyWith => _$ProjectCopyWithImpl<Project>(this as Project, _$identity);

  /// Serializes this Project to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Project;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Project&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.rootPath, _this.rootPath) || other.rootPath == _this.rootPath)&&(identical(other.isFavorite, _this.isFavorite) || other.isFavorite == _this.isFavorite)&&(identical(other.isCollapsed, _this.isCollapsed) || other.isCollapsed == _this.isCollapsed)&&(identical(other.isArchived, _this.isArchived) || other.isArchived == _this.isArchived)&&(identical(other.isLater, _this.isLater) || other.isLater == _this.isLater)&&(identical(other.preferredProvider, _this.preferredProvider) || other.preferredProvider == _this.preferredProvider)&&(identical(other.preferredModel, _this.preferredModel) || other.preferredModel == _this.preferredModel)&&(identical(other.preferredExternalEditor, _this.preferredExternalEditor) || other.preferredExternalEditor == _this.preferredExternalEditor)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Project;
  return Object.hash(runtimeType,_this.id,_this.name,_this.rootPath,_this.isFavorite,_this.isCollapsed,_this.isArchived,_this.isLater,_this.preferredProvider,_this.preferredModel,_this.preferredExternalEditor,_this.createdAt,_this.updatedAt);
}

@override
String toString() {
  final _this = this as Project;
  return 'Project(id: ${_this.id}, name: ${_this.name}, rootPath: ${_this.rootPath}, isFavorite: ${_this.isFavorite}, isCollapsed: ${_this.isCollapsed}, isArchived: ${_this.isArchived}, isLater: ${_this.isLater}, preferredProvider: ${_this.preferredProvider}, preferredModel: ${_this.preferredModel}, preferredExternalEditor: ${_this.preferredExternalEditor}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $ProjectCopyWith<$Res>  {
  factory $ProjectCopyWith(Project value, $Res Function(Project) _then) = _$ProjectCopyWithImpl;
@useResult
$Res call({
 String id, String name, String rootPath, bool isFavorite, bool isCollapsed, bool isArchived, bool isLater, String? preferredProvider, String? preferredModel, String? preferredExternalEditor, DateTime createdAt, DateTime updatedAt
});




}
/// @nodoc
class _$ProjectCopyWithImpl<$Res>
    implements $ProjectCopyWith<$Res> {
  _$ProjectCopyWithImpl(this._self, this._then);

  final Project _self;
  final $Res Function(Project) _then;

/// Create a copy of Project
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? rootPath = null,Object? isFavorite = null,Object? isCollapsed = null,Object? isArchived = null,Object? isLater = null,Object? preferredProvider = freezed,Object? preferredModel = freezed,Object? preferredExternalEditor = freezed,Object? createdAt = null,Object? updatedAt = null,}) {
  return _then(Project(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,rootPath: null == rootPath ? _self.rootPath : rootPath // ignore: cast_nullable_to_non_nullable
as String,isFavorite: null == isFavorite ? _self.isFavorite : isFavorite // ignore: cast_nullable_to_non_nullable
as bool,isCollapsed: null == isCollapsed ? _self.isCollapsed : isCollapsed // ignore: cast_nullable_to_non_nullable
as bool,isArchived: null == isArchived ? _self.isArchived : isArchived // ignore: cast_nullable_to_non_nullable
as bool,isLater: null == isLater ? _self.isLater : isLater // ignore: cast_nullable_to_non_nullable
as bool,preferredProvider: freezed == preferredProvider ? _self.preferredProvider : preferredProvider // ignore: cast_nullable_to_non_nullable
as String?,preferredModel: freezed == preferredModel ? _self.preferredModel : preferredModel // ignore: cast_nullable_to_non_nullable
as String?,preferredExternalEditor: freezed == preferredExternalEditor ? _self.preferredExternalEditor : preferredExternalEditor // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [Project].
extension ProjectPatterns on Project {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Project value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Project() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Project value)  $default,){
final _that = this;
switch (_that) {
case _Project():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Project value)?  $default,){
final _that = this;
switch (_that) {
case _Project() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String rootPath,  bool isFavorite,  bool isCollapsed,  bool isArchived,  bool isLater,  String? preferredProvider,  String? preferredModel,  String? preferredExternalEditor,  DateTime createdAt,  DateTime updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Project() when $default != null:
return $default(_that.id,_that.name,_that.rootPath,_that.isFavorite,_that.isCollapsed,_that.isArchived,_that.isLater,_that.preferredProvider,_that.preferredModel,_that.preferredExternalEditor,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String rootPath,  bool isFavorite,  bool isCollapsed,  bool isArchived,  bool isLater,  String? preferredProvider,  String? preferredModel,  String? preferredExternalEditor,  DateTime createdAt,  DateTime updatedAt)  $default,) {final _that = this;
switch (_that) {
case _Project():
return $default(_that.id,_that.name,_that.rootPath,_that.isFavorite,_that.isCollapsed,_that.isArchived,_that.isLater,_that.preferredProvider,_that.preferredModel,_that.preferredExternalEditor,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String rootPath,  bool isFavorite,  bool isCollapsed,  bool isArchived,  bool isLater,  String? preferredProvider,  String? preferredModel,  String? preferredExternalEditor,  DateTime createdAt,  DateTime updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _Project() when $default != null:
return $default(_that.id,_that.name,_that.rootPath,_that.isFavorite,_that.isCollapsed,_that.isArchived,_that.isLater,_that.preferredProvider,_that.preferredModel,_that.preferredExternalEditor,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Project implements Project {
  const _Project({required this.id, required this.name, required this.rootPath, this.isFavorite = false, this.isCollapsed = false, this.isArchived = false, this.isLater = false, this.preferredProvider, this.preferredModel, this.preferredExternalEditor, required this.createdAt, required this.updatedAt});
  factory _Project.fromJson(Map<String, dynamic> json) => _$ProjectFromJson(json);

@override final  String id;
@override final  String name;
@override final  String rootPath;
@override@JsonKey() final  bool isFavorite;
@override@JsonKey() final  bool isCollapsed;
@override@JsonKey() final  bool isArchived;
/// Set aside for later: listed under the Later tab instead of Active.
@override@JsonKey() final  bool isLater;
@override final  String? preferredProvider;
@override final  String? preferredModel;
@override final  String? preferredExternalEditor;
@override final  DateTime createdAt;
@override final  DateTime updatedAt;

/// Create a copy of Project
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProjectCopyWith<_Project> get copyWith => __$ProjectCopyWithImpl<_Project>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ProjectToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Project&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.rootPath, rootPath) || other.rootPath == rootPath)&&(identical(other.isFavorite, isFavorite) || other.isFavorite == isFavorite)&&(identical(other.isCollapsed, isCollapsed) || other.isCollapsed == isCollapsed)&&(identical(other.isArchived, isArchived) || other.isArchived == isArchived)&&(identical(other.isLater, isLater) || other.isLater == isLater)&&(identical(other.preferredProvider, preferredProvider) || other.preferredProvider == preferredProvider)&&(identical(other.preferredModel, preferredModel) || other.preferredModel == preferredModel)&&(identical(other.preferredExternalEditor, preferredExternalEditor) || other.preferredExternalEditor == preferredExternalEditor)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,rootPath,isFavorite,isCollapsed,isArchived,isLater,preferredProvider,preferredModel,preferredExternalEditor,createdAt,updatedAt);
}

@override
String toString() {
    return 'Project(id: $id, name: $name, rootPath: $rootPath, isFavorite: $isFavorite, isCollapsed: $isCollapsed, isArchived: $isArchived, isLater: $isLater, preferredProvider: $preferredProvider, preferredModel: $preferredModel, preferredExternalEditor: $preferredExternalEditor, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$ProjectCopyWith<$Res> implements $ProjectCopyWith<$Res> {
  factory _$ProjectCopyWith(_Project value, $Res Function(_Project) _then) = __$ProjectCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String rootPath, bool isFavorite, bool isCollapsed, bool isArchived, bool isLater, String? preferredProvider, String? preferredModel, String? preferredExternalEditor, DateTime createdAt, DateTime updatedAt
});




}
/// @nodoc
class __$ProjectCopyWithImpl<$Res>
    implements _$ProjectCopyWith<$Res> {
  __$ProjectCopyWithImpl(this._self, this._then);

  final _Project _self;
  final $Res Function(_Project) _then;

/// Create a copy of Project
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? rootPath = null,Object? isFavorite = null,Object? isCollapsed = null,Object? isArchived = null,Object? isLater = null,Object? preferredProvider = freezed,Object? preferredModel = freezed,Object? preferredExternalEditor = freezed,Object? createdAt = null,Object? updatedAt = null,}) {
  return _then(_Project(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,rootPath: null == rootPath ? _self.rootPath : rootPath // ignore: cast_nullable_to_non_nullable
as String,isFavorite: null == isFavorite ? _self.isFavorite : isFavorite // ignore: cast_nullable_to_non_nullable
as bool,isCollapsed: null == isCollapsed ? _self.isCollapsed : isCollapsed // ignore: cast_nullable_to_non_nullable
as bool,isArchived: null == isArchived ? _self.isArchived : isArchived // ignore: cast_nullable_to_non_nullable
as bool,isLater: null == isLater ? _self.isLater : isLater // ignore: cast_nullable_to_non_nullable
as bool,preferredProvider: freezed == preferredProvider ? _self.preferredProvider : preferredProvider // ignore: cast_nullable_to_non_nullable
as String?,preferredModel: freezed == preferredModel ? _self.preferredModel : preferredModel // ignore: cast_nullable_to_non_nullable
as String?,preferredExternalEditor: freezed == preferredExternalEditor ? _self.preferredExternalEditor : preferredExternalEditor // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
