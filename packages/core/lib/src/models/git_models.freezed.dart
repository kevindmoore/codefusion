// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'git_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$GitBaseline {

 String get assignmentId; String get repositoryDir; String get executionDir; String get branch; String get baseSha; String? get worktreePath; DateTime get capturedAt;
/// Create a copy of GitBaseline
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GitBaselineCopyWith<GitBaseline> get copyWith => _$GitBaselineCopyWithImpl<GitBaseline>(this as GitBaseline, _$identity);

  /// Serializes this GitBaseline to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as GitBaseline;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GitBaseline&&(identical(other.assignmentId, _this.assignmentId) || other.assignmentId == _this.assignmentId)&&(identical(other.repositoryDir, _this.repositoryDir) || other.repositoryDir == _this.repositoryDir)&&(identical(other.executionDir, _this.executionDir) || other.executionDir == _this.executionDir)&&(identical(other.branch, _this.branch) || other.branch == _this.branch)&&(identical(other.baseSha, _this.baseSha) || other.baseSha == _this.baseSha)&&(identical(other.worktreePath, _this.worktreePath) || other.worktreePath == _this.worktreePath)&&(identical(other.capturedAt, _this.capturedAt) || other.capturedAt == _this.capturedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as GitBaseline;
  return Object.hash(runtimeType,_this.assignmentId,_this.repositoryDir,_this.executionDir,_this.branch,_this.baseSha,_this.worktreePath,_this.capturedAt);
}

@override
String toString() {
  final _this = this as GitBaseline;
  return 'GitBaseline(assignmentId: ${_this.assignmentId}, repositoryDir: ${_this.repositoryDir}, executionDir: ${_this.executionDir}, branch: ${_this.branch}, baseSha: ${_this.baseSha}, worktreePath: ${_this.worktreePath}, capturedAt: ${_this.capturedAt})';
}


}

/// @nodoc
abstract mixin class $GitBaselineCopyWith<$Res>  {
  factory $GitBaselineCopyWith(GitBaseline value, $Res Function(GitBaseline) _then) = _$GitBaselineCopyWithImpl;
@useResult
$Res call({
 String assignmentId, String repositoryDir, String executionDir, String branch, String baseSha, String? worktreePath, DateTime capturedAt
});




}
/// @nodoc
class _$GitBaselineCopyWithImpl<$Res>
    implements $GitBaselineCopyWith<$Res> {
  _$GitBaselineCopyWithImpl(this._self, this._then);

  final GitBaseline _self;
  final $Res Function(GitBaseline) _then;

/// Create a copy of GitBaseline
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? assignmentId = null,Object? repositoryDir = null,Object? executionDir = null,Object? branch = null,Object? baseSha = null,Object? worktreePath = freezed,Object? capturedAt = null,}) {
  return _then(GitBaseline(
assignmentId: null == assignmentId ? _self.assignmentId : assignmentId // ignore: cast_nullable_to_non_nullable
as String,repositoryDir: null == repositoryDir ? _self.repositoryDir : repositoryDir // ignore: cast_nullable_to_non_nullable
as String,executionDir: null == executionDir ? _self.executionDir : executionDir // ignore: cast_nullable_to_non_nullable
as String,branch: null == branch ? _self.branch : branch // ignore: cast_nullable_to_non_nullable
as String,baseSha: null == baseSha ? _self.baseSha : baseSha // ignore: cast_nullable_to_non_nullable
as String,worktreePath: freezed == worktreePath ? _self.worktreePath : worktreePath // ignore: cast_nullable_to_non_nullable
as String?,capturedAt: null == capturedAt ? _self.capturedAt : capturedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [GitBaseline].
extension GitBaselinePatterns on GitBaseline {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GitBaseline value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GitBaseline() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GitBaseline value)  $default,){
final _that = this;
switch (_that) {
case _GitBaseline():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GitBaseline value)?  $default,){
final _that = this;
switch (_that) {
case _GitBaseline() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String assignmentId,  String repositoryDir,  String executionDir,  String branch,  String baseSha,  String? worktreePath,  DateTime capturedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GitBaseline() when $default != null:
return $default(_that.assignmentId,_that.repositoryDir,_that.executionDir,_that.branch,_that.baseSha,_that.worktreePath,_that.capturedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String assignmentId,  String repositoryDir,  String executionDir,  String branch,  String baseSha,  String? worktreePath,  DateTime capturedAt)  $default,) {final _that = this;
switch (_that) {
case _GitBaseline():
return $default(_that.assignmentId,_that.repositoryDir,_that.executionDir,_that.branch,_that.baseSha,_that.worktreePath,_that.capturedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String assignmentId,  String repositoryDir,  String executionDir,  String branch,  String baseSha,  String? worktreePath,  DateTime capturedAt)?  $default,) {final _that = this;
switch (_that) {
case _GitBaseline() when $default != null:
return $default(_that.assignmentId,_that.repositoryDir,_that.executionDir,_that.branch,_that.baseSha,_that.worktreePath,_that.capturedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GitBaseline implements GitBaseline {
  const _GitBaseline({required this.assignmentId, required this.repositoryDir, required this.executionDir, required this.branch, required this.baseSha, this.worktreePath, required this.capturedAt});
  factory _GitBaseline.fromJson(Map<String, dynamic> json) => _$GitBaselineFromJson(json);

@override final  String assignmentId;
@override final  String repositoryDir;
@override final  String executionDir;
@override final  String branch;
@override final  String baseSha;
@override final  String? worktreePath;
@override final  DateTime capturedAt;

/// Create a copy of GitBaseline
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GitBaselineCopyWith<_GitBaseline> get copyWith => __$GitBaselineCopyWithImpl<_GitBaseline>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GitBaselineToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GitBaseline&&(identical(other.assignmentId, assignmentId) || other.assignmentId == assignmentId)&&(identical(other.repositoryDir, repositoryDir) || other.repositoryDir == repositoryDir)&&(identical(other.executionDir, executionDir) || other.executionDir == executionDir)&&(identical(other.branch, branch) || other.branch == branch)&&(identical(other.baseSha, baseSha) || other.baseSha == baseSha)&&(identical(other.worktreePath, worktreePath) || other.worktreePath == worktreePath)&&(identical(other.capturedAt, capturedAt) || other.capturedAt == capturedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,assignmentId,repositoryDir,executionDir,branch,baseSha,worktreePath,capturedAt);
}

@override
String toString() {
    return 'GitBaseline(assignmentId: $assignmentId, repositoryDir: $repositoryDir, executionDir: $executionDir, branch: $branch, baseSha: $baseSha, worktreePath: $worktreePath, capturedAt: $capturedAt)';
}


}

/// @nodoc
abstract mixin class _$GitBaselineCopyWith<$Res> implements $GitBaselineCopyWith<$Res> {
  factory _$GitBaselineCopyWith(_GitBaseline value, $Res Function(_GitBaseline) _then) = __$GitBaselineCopyWithImpl;
@override @useResult
$Res call({
 String assignmentId, String repositoryDir, String executionDir, String branch, String baseSha, String? worktreePath, DateTime capturedAt
});




}
/// @nodoc
class __$GitBaselineCopyWithImpl<$Res>
    implements _$GitBaselineCopyWith<$Res> {
  __$GitBaselineCopyWithImpl(this._self, this._then);

  final _GitBaseline _self;
  final $Res Function(_GitBaseline) _then;

/// Create a copy of GitBaseline
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? assignmentId = null,Object? repositoryDir = null,Object? executionDir = null,Object? branch = null,Object? baseSha = null,Object? worktreePath = freezed,Object? capturedAt = null,}) {
  return _then(_GitBaseline(
assignmentId: null == assignmentId ? _self.assignmentId : assignmentId // ignore: cast_nullable_to_non_nullable
as String,repositoryDir: null == repositoryDir ? _self.repositoryDir : repositoryDir // ignore: cast_nullable_to_non_nullable
as String,executionDir: null == executionDir ? _self.executionDir : executionDir // ignore: cast_nullable_to_non_nullable
as String,branch: null == branch ? _self.branch : branch // ignore: cast_nullable_to_non_nullable
as String,baseSha: null == baseSha ? _self.baseSha : baseSha // ignore: cast_nullable_to_non_nullable
as String,worktreePath: freezed == worktreePath ? _self.worktreePath : worktreePath // ignore: cast_nullable_to_non_nullable
as String?,capturedAt: null == capturedAt ? _self.capturedAt : capturedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}


/// @nodoc
mixin _$GitWorktreeInfo {

 String get path; String get headSha; String? get branch; bool get isMain;
/// Create a copy of GitWorktreeInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GitWorktreeInfoCopyWith<GitWorktreeInfo> get copyWith => _$GitWorktreeInfoCopyWithImpl<GitWorktreeInfo>(this as GitWorktreeInfo, _$identity);

  /// Serializes this GitWorktreeInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as GitWorktreeInfo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GitWorktreeInfo&&(identical(other.path, _this.path) || other.path == _this.path)&&(identical(other.headSha, _this.headSha) || other.headSha == _this.headSha)&&(identical(other.branch, _this.branch) || other.branch == _this.branch)&&(identical(other.isMain, _this.isMain) || other.isMain == _this.isMain));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as GitWorktreeInfo;
  return Object.hash(runtimeType,_this.path,_this.headSha,_this.branch,_this.isMain);
}

@override
String toString() {
  final _this = this as GitWorktreeInfo;
  return 'GitWorktreeInfo(path: ${_this.path}, headSha: ${_this.headSha}, branch: ${_this.branch}, isMain: ${_this.isMain})';
}


}

/// @nodoc
abstract mixin class $GitWorktreeInfoCopyWith<$Res>  {
  factory $GitWorktreeInfoCopyWith(GitWorktreeInfo value, $Res Function(GitWorktreeInfo) _then) = _$GitWorktreeInfoCopyWithImpl;
@useResult
$Res call({
 String path, String headSha, String? branch, bool isMain
});




}
/// @nodoc
class _$GitWorktreeInfoCopyWithImpl<$Res>
    implements $GitWorktreeInfoCopyWith<$Res> {
  _$GitWorktreeInfoCopyWithImpl(this._self, this._then);

  final GitWorktreeInfo _self;
  final $Res Function(GitWorktreeInfo) _then;

/// Create a copy of GitWorktreeInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,Object? headSha = null,Object? branch = freezed,Object? isMain = null,}) {
  return _then(GitWorktreeInfo(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,headSha: null == headSha ? _self.headSha : headSha // ignore: cast_nullable_to_non_nullable
as String,branch: freezed == branch ? _self.branch : branch // ignore: cast_nullable_to_non_nullable
as String?,isMain: null == isMain ? _self.isMain : isMain // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [GitWorktreeInfo].
extension GitWorktreeInfoPatterns on GitWorktreeInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GitWorktreeInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GitWorktreeInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GitWorktreeInfo value)  $default,){
final _that = this;
switch (_that) {
case _GitWorktreeInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GitWorktreeInfo value)?  $default,){
final _that = this;
switch (_that) {
case _GitWorktreeInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String path,  String headSha,  String? branch,  bool isMain)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GitWorktreeInfo() when $default != null:
return $default(_that.path,_that.headSha,_that.branch,_that.isMain);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String path,  String headSha,  String? branch,  bool isMain)  $default,) {final _that = this;
switch (_that) {
case _GitWorktreeInfo():
return $default(_that.path,_that.headSha,_that.branch,_that.isMain);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String path,  String headSha,  String? branch,  bool isMain)?  $default,) {final _that = this;
switch (_that) {
case _GitWorktreeInfo() when $default != null:
return $default(_that.path,_that.headSha,_that.branch,_that.isMain);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GitWorktreeInfo implements GitWorktreeInfo {
  const _GitWorktreeInfo({required this.path, required this.headSha, this.branch, this.isMain = false});
  factory _GitWorktreeInfo.fromJson(Map<String, dynamic> json) => _$GitWorktreeInfoFromJson(json);

@override final  String path;
@override final  String headSha;
@override final  String? branch;
@override@JsonKey() final  bool isMain;

/// Create a copy of GitWorktreeInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GitWorktreeInfoCopyWith<_GitWorktreeInfo> get copyWith => __$GitWorktreeInfoCopyWithImpl<_GitWorktreeInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GitWorktreeInfoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GitWorktreeInfo&&(identical(other.path, path) || other.path == path)&&(identical(other.headSha, headSha) || other.headSha == headSha)&&(identical(other.branch, branch) || other.branch == branch)&&(identical(other.isMain, isMain) || other.isMain == isMain));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,path,headSha,branch,isMain);
}

@override
String toString() {
    return 'GitWorktreeInfo(path: $path, headSha: $headSha, branch: $branch, isMain: $isMain)';
}


}

/// @nodoc
abstract mixin class _$GitWorktreeInfoCopyWith<$Res> implements $GitWorktreeInfoCopyWith<$Res> {
  factory _$GitWorktreeInfoCopyWith(_GitWorktreeInfo value, $Res Function(_GitWorktreeInfo) _then) = __$GitWorktreeInfoCopyWithImpl;
@override @useResult
$Res call({
 String path, String headSha, String? branch, bool isMain
});




}
/// @nodoc
class __$GitWorktreeInfoCopyWithImpl<$Res>
    implements _$GitWorktreeInfoCopyWith<$Res> {
  __$GitWorktreeInfoCopyWithImpl(this._self, this._then);

  final _GitWorktreeInfo _self;
  final $Res Function(_GitWorktreeInfo) _then;

/// Create a copy of GitWorktreeInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,Object? headSha = null,Object? branch = freezed,Object? isMain = null,}) {
  return _then(_GitWorktreeInfo(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,headSha: null == headSha ? _self.headSha : headSha // ignore: cast_nullable_to_non_nullable
as String,branch: freezed == branch ? _self.branch : branch // ignore: cast_nullable_to_non_nullable
as String?,isMain: null == isMain ? _self.isMain : isMain // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$GitChangedFile {

 String get path; String get status; int get additions; int get deletions; bool get isReviewed;
/// Create a copy of GitChangedFile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GitChangedFileCopyWith<GitChangedFile> get copyWith => _$GitChangedFileCopyWithImpl<GitChangedFile>(this as GitChangedFile, _$identity);

  /// Serializes this GitChangedFile to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as GitChangedFile;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GitChangedFile&&(identical(other.path, _this.path) || other.path == _this.path)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.additions, _this.additions) || other.additions == _this.additions)&&(identical(other.deletions, _this.deletions) || other.deletions == _this.deletions)&&(identical(other.isReviewed, _this.isReviewed) || other.isReviewed == _this.isReviewed));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as GitChangedFile;
  return Object.hash(runtimeType,_this.path,_this.status,_this.additions,_this.deletions,_this.isReviewed);
}

@override
String toString() {
  final _this = this as GitChangedFile;
  return 'GitChangedFile(path: ${_this.path}, status: ${_this.status}, additions: ${_this.additions}, deletions: ${_this.deletions}, isReviewed: ${_this.isReviewed})';
}


}

/// @nodoc
abstract mixin class $GitChangedFileCopyWith<$Res>  {
  factory $GitChangedFileCopyWith(GitChangedFile value, $Res Function(GitChangedFile) _then) = _$GitChangedFileCopyWithImpl;
@useResult
$Res call({
 String path, String status, int additions, int deletions, bool isReviewed
});




}
/// @nodoc
class _$GitChangedFileCopyWithImpl<$Res>
    implements $GitChangedFileCopyWith<$Res> {
  _$GitChangedFileCopyWithImpl(this._self, this._then);

  final GitChangedFile _self;
  final $Res Function(GitChangedFile) _then;

/// Create a copy of GitChangedFile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,Object? status = null,Object? additions = null,Object? deletions = null,Object? isReviewed = null,}) {
  return _then(GitChangedFile(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,additions: null == additions ? _self.additions : additions // ignore: cast_nullable_to_non_nullable
as int,deletions: null == deletions ? _self.deletions : deletions // ignore: cast_nullable_to_non_nullable
as int,isReviewed: null == isReviewed ? _self.isReviewed : isReviewed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [GitChangedFile].
extension GitChangedFilePatterns on GitChangedFile {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GitChangedFile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GitChangedFile() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GitChangedFile value)  $default,){
final _that = this;
switch (_that) {
case _GitChangedFile():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GitChangedFile value)?  $default,){
final _that = this;
switch (_that) {
case _GitChangedFile() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String path,  String status,  int additions,  int deletions,  bool isReviewed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GitChangedFile() when $default != null:
return $default(_that.path,_that.status,_that.additions,_that.deletions,_that.isReviewed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String path,  String status,  int additions,  int deletions,  bool isReviewed)  $default,) {final _that = this;
switch (_that) {
case _GitChangedFile():
return $default(_that.path,_that.status,_that.additions,_that.deletions,_that.isReviewed);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String path,  String status,  int additions,  int deletions,  bool isReviewed)?  $default,) {final _that = this;
switch (_that) {
case _GitChangedFile() when $default != null:
return $default(_that.path,_that.status,_that.additions,_that.deletions,_that.isReviewed);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GitChangedFile implements GitChangedFile {
  const _GitChangedFile({required this.path, required this.status, required this.additions, required this.deletions, this.isReviewed = false});
  factory _GitChangedFile.fromJson(Map<String, dynamic> json) => _$GitChangedFileFromJson(json);

@override final  String path;
@override final  String status;
@override final  int additions;
@override final  int deletions;
@override@JsonKey() final  bool isReviewed;

/// Create a copy of GitChangedFile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GitChangedFileCopyWith<_GitChangedFile> get copyWith => __$GitChangedFileCopyWithImpl<_GitChangedFile>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GitChangedFileToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _GitChangedFile&&(identical(other.path, path) || other.path == path)&&(identical(other.status, status) || other.status == status)&&(identical(other.additions, additions) || other.additions == additions)&&(identical(other.deletions, deletions) || other.deletions == deletions)&&(identical(other.isReviewed, isReviewed) || other.isReviewed == isReviewed));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,path,status,additions,deletions,isReviewed);
}

@override
String toString() {
    return 'GitChangedFile(path: $path, status: $status, additions: $additions, deletions: $deletions, isReviewed: $isReviewed)';
}


}

/// @nodoc
abstract mixin class _$GitChangedFileCopyWith<$Res> implements $GitChangedFileCopyWith<$Res> {
  factory _$GitChangedFileCopyWith(_GitChangedFile value, $Res Function(_GitChangedFile) _then) = __$GitChangedFileCopyWithImpl;
@override @useResult
$Res call({
 String path, String status, int additions, int deletions, bool isReviewed
});




}
/// @nodoc
class __$GitChangedFileCopyWithImpl<$Res>
    implements _$GitChangedFileCopyWith<$Res> {
  __$GitChangedFileCopyWithImpl(this._self, this._then);

  final _GitChangedFile _self;
  final $Res Function(_GitChangedFile) _then;

/// Create a copy of GitChangedFile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,Object? status = null,Object? additions = null,Object? deletions = null,Object? isReviewed = null,}) {
  return _then(_GitChangedFile(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,additions: null == additions ? _self.additions : additions // ignore: cast_nullable_to_non_nullable
as int,deletions: null == deletions ? _self.deletions : deletions // ignore: cast_nullable_to_non_nullable
as int,isReviewed: null == isReviewed ? _self.isReviewed : isReviewed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$DiffLine {

 DiffLineKind get kind; String get content; int? get oldLineNumber; int? get newLineNumber;
/// Create a copy of DiffLine
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DiffLineCopyWith<DiffLine> get copyWith => _$DiffLineCopyWithImpl<DiffLine>(this as DiffLine, _$identity);

  /// Serializes this DiffLine to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as DiffLine;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DiffLine&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.content, _this.content) || other.content == _this.content)&&(identical(other.oldLineNumber, _this.oldLineNumber) || other.oldLineNumber == _this.oldLineNumber)&&(identical(other.newLineNumber, _this.newLineNumber) || other.newLineNumber == _this.newLineNumber));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as DiffLine;
  return Object.hash(runtimeType,_this.kind,_this.content,_this.oldLineNumber,_this.newLineNumber);
}

@override
String toString() {
  final _this = this as DiffLine;
  return 'DiffLine(kind: ${_this.kind}, content: ${_this.content}, oldLineNumber: ${_this.oldLineNumber}, newLineNumber: ${_this.newLineNumber})';
}


}

/// @nodoc
abstract mixin class $DiffLineCopyWith<$Res>  {
  factory $DiffLineCopyWith(DiffLine value, $Res Function(DiffLine) _then) = _$DiffLineCopyWithImpl;
@useResult
$Res call({
 DiffLineKind kind, String content, int? oldLineNumber, int? newLineNumber
});




}
/// @nodoc
class _$DiffLineCopyWithImpl<$Res>
    implements $DiffLineCopyWith<$Res> {
  _$DiffLineCopyWithImpl(this._self, this._then);

  final DiffLine _self;
  final $Res Function(DiffLine) _then;

/// Create a copy of DiffLine
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? content = null,Object? oldLineNumber = freezed,Object? newLineNumber = freezed,}) {
  return _then(DiffLine(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as DiffLineKind,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,oldLineNumber: freezed == oldLineNumber ? _self.oldLineNumber : oldLineNumber // ignore: cast_nullable_to_non_nullable
as int?,newLineNumber: freezed == newLineNumber ? _self.newLineNumber : newLineNumber // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [DiffLine].
extension DiffLinePatterns on DiffLine {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DiffLine value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DiffLine() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DiffLine value)  $default,){
final _that = this;
switch (_that) {
case _DiffLine():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DiffLine value)?  $default,){
final _that = this;
switch (_that) {
case _DiffLine() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( DiffLineKind kind,  String content,  int? oldLineNumber,  int? newLineNumber)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DiffLine() when $default != null:
return $default(_that.kind,_that.content,_that.oldLineNumber,_that.newLineNumber);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( DiffLineKind kind,  String content,  int? oldLineNumber,  int? newLineNumber)  $default,) {final _that = this;
switch (_that) {
case _DiffLine():
return $default(_that.kind,_that.content,_that.oldLineNumber,_that.newLineNumber);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( DiffLineKind kind,  String content,  int? oldLineNumber,  int? newLineNumber)?  $default,) {final _that = this;
switch (_that) {
case _DiffLine() when $default != null:
return $default(_that.kind,_that.content,_that.oldLineNumber,_that.newLineNumber);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DiffLine implements DiffLine {
  const _DiffLine({required this.kind, required this.content, this.oldLineNumber, this.newLineNumber});
  factory _DiffLine.fromJson(Map<String, dynamic> json) => _$DiffLineFromJson(json);

@override final  DiffLineKind kind;
@override final  String content;
@override final  int? oldLineNumber;
@override final  int? newLineNumber;

/// Create a copy of DiffLine
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DiffLineCopyWith<_DiffLine> get copyWith => __$DiffLineCopyWithImpl<_DiffLine>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DiffLineToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DiffLine&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.content, content) || other.content == content)&&(identical(other.oldLineNumber, oldLineNumber) || other.oldLineNumber == oldLineNumber)&&(identical(other.newLineNumber, newLineNumber) || other.newLineNumber == newLineNumber));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,kind,content,oldLineNumber,newLineNumber);
}

@override
String toString() {
    return 'DiffLine(kind: $kind, content: $content, oldLineNumber: $oldLineNumber, newLineNumber: $newLineNumber)';
}


}

/// @nodoc
abstract mixin class _$DiffLineCopyWith<$Res> implements $DiffLineCopyWith<$Res> {
  factory _$DiffLineCopyWith(_DiffLine value, $Res Function(_DiffLine) _then) = __$DiffLineCopyWithImpl;
@override @useResult
$Res call({
 DiffLineKind kind, String content, int? oldLineNumber, int? newLineNumber
});




}
/// @nodoc
class __$DiffLineCopyWithImpl<$Res>
    implements _$DiffLineCopyWith<$Res> {
  __$DiffLineCopyWithImpl(this._self, this._then);

  final _DiffLine _self;
  final $Res Function(_DiffLine) _then;

/// Create a copy of DiffLine
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? content = null,Object? oldLineNumber = freezed,Object? newLineNumber = freezed,}) {
  return _then(_DiffLine(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as DiffLineKind,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,oldLineNumber: freezed == oldLineNumber ? _self.oldLineNumber : oldLineNumber // ignore: cast_nullable_to_non_nullable
as int?,newLineNumber: freezed == newLineNumber ? _self.newLineNumber : newLineNumber // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}


/// @nodoc
mixin _$DiffHunk {

 String get header; int get oldStart; int get oldCount; int get newStart; int get newCount; List<DiffLine> get lines;
/// Create a copy of DiffHunk
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DiffHunkCopyWith<DiffHunk> get copyWith => _$DiffHunkCopyWithImpl<DiffHunk>(this as DiffHunk, _$identity);

  /// Serializes this DiffHunk to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as DiffHunk;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DiffHunk&&(identical(other.header, _this.header) || other.header == _this.header)&&(identical(other.oldStart, _this.oldStart) || other.oldStart == _this.oldStart)&&(identical(other.oldCount, _this.oldCount) || other.oldCount == _this.oldCount)&&(identical(other.newStart, _this.newStart) || other.newStart == _this.newStart)&&(identical(other.newCount, _this.newCount) || other.newCount == _this.newCount)&&const DeepCollectionEquality().equals(other.lines, _this.lines));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as DiffHunk;
  return Object.hash(runtimeType,_this.header,_this.oldStart,_this.oldCount,_this.newStart,_this.newCount,const DeepCollectionEquality().hash(_this.lines));
}

@override
String toString() {
  final _this = this as DiffHunk;
  return 'DiffHunk(header: ${_this.header}, oldStart: ${_this.oldStart}, oldCount: ${_this.oldCount}, newStart: ${_this.newStart}, newCount: ${_this.newCount}, lines: ${_this.lines})';
}


}

/// @nodoc
abstract mixin class $DiffHunkCopyWith<$Res>  {
  factory $DiffHunkCopyWith(DiffHunk value, $Res Function(DiffHunk) _then) = _$DiffHunkCopyWithImpl;
@useResult
$Res call({
 String header, int oldStart, int oldCount, int newStart, int newCount, List<DiffLine> lines
});




}
/// @nodoc
class _$DiffHunkCopyWithImpl<$Res>
    implements $DiffHunkCopyWith<$Res> {
  _$DiffHunkCopyWithImpl(this._self, this._then);

  final DiffHunk _self;
  final $Res Function(DiffHunk) _then;

/// Create a copy of DiffHunk
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? header = null,Object? oldStart = null,Object? oldCount = null,Object? newStart = null,Object? newCount = null,Object? lines = null,}) {
  return _then(DiffHunk(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as String,oldStart: null == oldStart ? _self.oldStart : oldStart // ignore: cast_nullable_to_non_nullable
as int,oldCount: null == oldCount ? _self.oldCount : oldCount // ignore: cast_nullable_to_non_nullable
as int,newStart: null == newStart ? _self.newStart : newStart // ignore: cast_nullable_to_non_nullable
as int,newCount: null == newCount ? _self.newCount : newCount // ignore: cast_nullable_to_non_nullable
as int,lines: null == lines ? _self.lines : lines // ignore: cast_nullable_to_non_nullable
as List<DiffLine>,
  ));
}

}


/// Adds pattern-matching-related methods to [DiffHunk].
extension DiffHunkPatterns on DiffHunk {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DiffHunk value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DiffHunk() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DiffHunk value)  $default,){
final _that = this;
switch (_that) {
case _DiffHunk():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DiffHunk value)?  $default,){
final _that = this;
switch (_that) {
case _DiffHunk() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String header,  int oldStart,  int oldCount,  int newStart,  int newCount,  List<DiffLine> lines)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DiffHunk() when $default != null:
return $default(_that.header,_that.oldStart,_that.oldCount,_that.newStart,_that.newCount,_that.lines);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String header,  int oldStart,  int oldCount,  int newStart,  int newCount,  List<DiffLine> lines)  $default,) {final _that = this;
switch (_that) {
case _DiffHunk():
return $default(_that.header,_that.oldStart,_that.oldCount,_that.newStart,_that.newCount,_that.lines);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String header,  int oldStart,  int oldCount,  int newStart,  int newCount,  List<DiffLine> lines)?  $default,) {final _that = this;
switch (_that) {
case _DiffHunk() when $default != null:
return $default(_that.header,_that.oldStart,_that.oldCount,_that.newStart,_that.newCount,_that.lines);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DiffHunk implements DiffHunk {
  const _DiffHunk({required this.header, required this.oldStart, required this.oldCount, required this.newStart, required this.newCount,  List<DiffLine> lines = const <DiffLine>[]}): _lines = lines;
  factory _DiffHunk.fromJson(Map<String, dynamic> json) => _$DiffHunkFromJson(json);

@override final  String header;
@override final  int oldStart;
@override final  int oldCount;
@override final  int newStart;
@override final  int newCount;
 final  List<DiffLine> _lines;
@override@JsonKey() List<DiffLine> get lines {
  if (_lines is EqualUnmodifiableListView) return _lines;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_lines);
}


/// Create a copy of DiffHunk
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DiffHunkCopyWith<_DiffHunk> get copyWith => __$DiffHunkCopyWithImpl<_DiffHunk>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DiffHunkToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DiffHunk&&(identical(other.header, header) || other.header == header)&&(identical(other.oldStart, oldStart) || other.oldStart == oldStart)&&(identical(other.oldCount, oldCount) || other.oldCount == oldCount)&&(identical(other.newStart, newStart) || other.newStart == newStart)&&(identical(other.newCount, newCount) || other.newCount == newCount)&&const DeepCollectionEquality().equals(other.lines, _lines));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,header,oldStart,oldCount,newStart,newCount,const DeepCollectionEquality().hash(_lines));
}

@override
String toString() {
    return 'DiffHunk(header: $header, oldStart: $oldStart, oldCount: $oldCount, newStart: $newStart, newCount: $newCount, lines: $lines)';
}


}

/// @nodoc
abstract mixin class _$DiffHunkCopyWith<$Res> implements $DiffHunkCopyWith<$Res> {
  factory _$DiffHunkCopyWith(_DiffHunk value, $Res Function(_DiffHunk) _then) = __$DiffHunkCopyWithImpl;
@override @useResult
$Res call({
 String header, int oldStart, int oldCount, int newStart, int newCount, List<DiffLine> lines
});




}
/// @nodoc
class __$DiffHunkCopyWithImpl<$Res>
    implements _$DiffHunkCopyWith<$Res> {
  __$DiffHunkCopyWithImpl(this._self, this._then);

  final _DiffHunk _self;
  final $Res Function(_DiffHunk) _then;

/// Create a copy of DiffHunk
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? header = null,Object? oldStart = null,Object? oldCount = null,Object? newStart = null,Object? newCount = null,Object? lines = null,}) {
  return _then(_DiffHunk(
header: null == header ? _self.header : header // ignore: cast_nullable_to_non_nullable
as String,oldStart: null == oldStart ? _self.oldStart : oldStart // ignore: cast_nullable_to_non_nullable
as int,oldCount: null == oldCount ? _self.oldCount : oldCount // ignore: cast_nullable_to_non_nullable
as int,newStart: null == newStart ? _self.newStart : newStart // ignore: cast_nullable_to_non_nullable
as int,newCount: null == newCount ? _self.newCount : newCount // ignore: cast_nullable_to_non_nullable
as int,lines: null == lines ? _self._lines : lines // ignore: cast_nullable_to_non_nullable
as List<DiffLine>,
  ));
}


}

// dart format on
