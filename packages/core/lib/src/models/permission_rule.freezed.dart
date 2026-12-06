// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'permission_rule.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$PermissionRule {

 String get id;/// Claude Code permission syntax, e.g. `Bash(python3 -c *)` or
/// `Edit(/repo/lib/**)`. A bare tool name matches every use of the tool.
 String get pattern;/// `true` for Always allow, `false` for Always deny.
 bool get allow;/// Project the rule applies to; `null` applies to every project.
 String? get projectId; DateTime get createdAt;
/// Create a copy of PermissionRule
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PermissionRuleCopyWith<PermissionRule> get copyWith => _$PermissionRuleCopyWithImpl<PermissionRule>(this as PermissionRule, _$identity);

  /// Serializes this PermissionRule to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PermissionRule;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PermissionRule&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.pattern, _this.pattern) || other.pattern == _this.pattern)&&(identical(other.allow, _this.allow) || other.allow == _this.allow)&&(identical(other.projectId, _this.projectId) || other.projectId == _this.projectId)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PermissionRule;
  return Object.hash(runtimeType,_this.id,_this.pattern,_this.allow,_this.projectId,_this.createdAt);
}

@override
String toString() {
  final _this = this as PermissionRule;
  return 'PermissionRule(id: ${_this.id}, pattern: ${_this.pattern}, allow: ${_this.allow}, projectId: ${_this.projectId}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $PermissionRuleCopyWith<$Res>  {
  factory $PermissionRuleCopyWith(PermissionRule value, $Res Function(PermissionRule) _then) = _$PermissionRuleCopyWithImpl;
@useResult
$Res call({
 String id, String pattern, bool allow, String? projectId, DateTime createdAt
});




}
/// @nodoc
class _$PermissionRuleCopyWithImpl<$Res>
    implements $PermissionRuleCopyWith<$Res> {
  _$PermissionRuleCopyWithImpl(this._self, this._then);

  final PermissionRule _self;
  final $Res Function(PermissionRule) _then;

/// Create a copy of PermissionRule
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? pattern = null,Object? allow = null,Object? projectId = freezed,Object? createdAt = null,}) {
  return _then(PermissionRule(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,pattern: null == pattern ? _self.pattern : pattern // ignore: cast_nullable_to_non_nullable
as String,allow: null == allow ? _self.allow : allow // ignore: cast_nullable_to_non_nullable
as bool,projectId: freezed == projectId ? _self.projectId : projectId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [PermissionRule].
extension PermissionRulePatterns on PermissionRule {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PermissionRule value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PermissionRule() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PermissionRule value)  $default,){
final _that = this;
switch (_that) {
case _PermissionRule():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PermissionRule value)?  $default,){
final _that = this;
switch (_that) {
case _PermissionRule() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String pattern,  bool allow,  String? projectId,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PermissionRule() when $default != null:
return $default(_that.id,_that.pattern,_that.allow,_that.projectId,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String pattern,  bool allow,  String? projectId,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _PermissionRule():
return $default(_that.id,_that.pattern,_that.allow,_that.projectId,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String pattern,  bool allow,  String? projectId,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _PermissionRule() when $default != null:
return $default(_that.id,_that.pattern,_that.allow,_that.projectId,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PermissionRule implements PermissionRule {
  const _PermissionRule({required this.id, required this.pattern, required this.allow, this.projectId, required this.createdAt});
  factory _PermissionRule.fromJson(Map<String, dynamic> json) => _$PermissionRuleFromJson(json);

@override final  String id;
/// Claude Code permission syntax, e.g. `Bash(python3 -c *)` or
/// `Edit(/repo/lib/**)`. A bare tool name matches every use of the tool.
@override final  String pattern;
/// `true` for Always allow, `false` for Always deny.
@override final  bool allow;
/// Project the rule applies to; `null` applies to every project.
@override final  String? projectId;
@override final  DateTime createdAt;

/// Create a copy of PermissionRule
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PermissionRuleCopyWith<_PermissionRule> get copyWith => __$PermissionRuleCopyWithImpl<_PermissionRule>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PermissionRuleToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PermissionRule&&(identical(other.id, id) || other.id == id)&&(identical(other.pattern, pattern) || other.pattern == pattern)&&(identical(other.allow, allow) || other.allow == allow)&&(identical(other.projectId, projectId) || other.projectId == projectId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,pattern,allow,projectId,createdAt);
}

@override
String toString() {
    return 'PermissionRule(id: $id, pattern: $pattern, allow: $allow, projectId: $projectId, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$PermissionRuleCopyWith<$Res> implements $PermissionRuleCopyWith<$Res> {
  factory _$PermissionRuleCopyWith(_PermissionRule value, $Res Function(_PermissionRule) _then) = __$PermissionRuleCopyWithImpl;
@override @useResult
$Res call({
 String id, String pattern, bool allow, String? projectId, DateTime createdAt
});




}
/// @nodoc
class __$PermissionRuleCopyWithImpl<$Res>
    implements _$PermissionRuleCopyWith<$Res> {
  __$PermissionRuleCopyWithImpl(this._self, this._then);

  final _PermissionRule _self;
  final $Res Function(_PermissionRule) _then;

/// Create a copy of PermissionRule
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? pattern = null,Object? allow = null,Object? projectId = freezed,Object? createdAt = null,}) {
  return _then(_PermissionRule(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,pattern: null == pattern ? _self.pattern : pattern // ignore: cast_nullable_to_non_nullable
as String,allow: null == allow ? _self.allow : allow // ignore: cast_nullable_to_non_nullable
as bool,projectId: freezed == projectId ? _self.projectId : projectId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
