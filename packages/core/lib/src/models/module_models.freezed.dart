// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'module_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ModuleFieldSchema {

 String get key; String get label; ModuleFieldType get type; bool get required; String? get defaultValue; List<String> get options;
/// Create a copy of ModuleFieldSchema
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ModuleFieldSchemaCopyWith<ModuleFieldSchema> get copyWith => _$ModuleFieldSchemaCopyWithImpl<ModuleFieldSchema>(this as ModuleFieldSchema, _$identity);

  /// Serializes this ModuleFieldSchema to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ModuleFieldSchema;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ModuleFieldSchema&&(identical(other.key, _this.key) || other.key == _this.key)&&(identical(other.label, _this.label) || other.label == _this.label)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.required, _this.required) || other.required == _this.required)&&(identical(other.defaultValue, _this.defaultValue) || other.defaultValue == _this.defaultValue)&&const DeepCollectionEquality().equals(other.options, _this.options));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ModuleFieldSchema;
  return Object.hash(runtimeType,_this.key,_this.label,_this.type,_this.required,_this.defaultValue,const DeepCollectionEquality().hash(_this.options));
}

@override
String toString() {
  final _this = this as ModuleFieldSchema;
  return 'ModuleFieldSchema(key: ${_this.key}, label: ${_this.label}, type: ${_this.type}, required: ${_this.required}, defaultValue: ${_this.defaultValue}, options: ${_this.options})';
}


}

/// @nodoc
abstract mixin class $ModuleFieldSchemaCopyWith<$Res>  {
  factory $ModuleFieldSchemaCopyWith(ModuleFieldSchema value, $Res Function(ModuleFieldSchema) _then) = _$ModuleFieldSchemaCopyWithImpl;
@useResult
$Res call({
 String key, String label, ModuleFieldType type, bool required, String? defaultValue, List<String> options
});




}
/// @nodoc
class _$ModuleFieldSchemaCopyWithImpl<$Res>
    implements $ModuleFieldSchemaCopyWith<$Res> {
  _$ModuleFieldSchemaCopyWithImpl(this._self, this._then);

  final ModuleFieldSchema _self;
  final $Res Function(ModuleFieldSchema) _then;

/// Create a copy of ModuleFieldSchema
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? label = null,Object? type = null,Object? required = null,Object? defaultValue = freezed,Object? options = null,}) {
  return _then(ModuleFieldSchema(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as ModuleFieldType,required: null == required ? _self.required : required // ignore: cast_nullable_to_non_nullable
as bool,defaultValue: freezed == defaultValue ? _self.defaultValue : defaultValue // ignore: cast_nullable_to_non_nullable
as String?,options: null == options ? _self.options : options // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [ModuleFieldSchema].
extension ModuleFieldSchemaPatterns on ModuleFieldSchema {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ModuleFieldSchema value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ModuleFieldSchema() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ModuleFieldSchema value)  $default,){
final _that = this;
switch (_that) {
case _ModuleFieldSchema():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ModuleFieldSchema value)?  $default,){
final _that = this;
switch (_that) {
case _ModuleFieldSchema() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key,  String label,  ModuleFieldType type,  bool required,  String? defaultValue,  List<String> options)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ModuleFieldSchema() when $default != null:
return $default(_that.key,_that.label,_that.type,_that.required,_that.defaultValue,_that.options);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key,  String label,  ModuleFieldType type,  bool required,  String? defaultValue,  List<String> options)  $default,) {final _that = this;
switch (_that) {
case _ModuleFieldSchema():
return $default(_that.key,_that.label,_that.type,_that.required,_that.defaultValue,_that.options);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key,  String label,  ModuleFieldType type,  bool required,  String? defaultValue,  List<String> options)?  $default,) {final _that = this;
switch (_that) {
case _ModuleFieldSchema() when $default != null:
return $default(_that.key,_that.label,_that.type,_that.required,_that.defaultValue,_that.options);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ModuleFieldSchema implements ModuleFieldSchema {
  const _ModuleFieldSchema({required this.key, required this.label, required this.type, this.required = false, this.defaultValue,  List<String> options = const <String>[]}): _options = options;
  factory _ModuleFieldSchema.fromJson(Map<String, dynamic> json) => _$ModuleFieldSchemaFromJson(json);

@override final  String key;
@override final  String label;
@override final  ModuleFieldType type;
@override@JsonKey() final  bool required;
@override final  String? defaultValue;
 final  List<String> _options;
@override@JsonKey() List<String> get options {
  if (_options is EqualUnmodifiableListView) return _options;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_options);
}


/// Create a copy of ModuleFieldSchema
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ModuleFieldSchemaCopyWith<_ModuleFieldSchema> get copyWith => __$ModuleFieldSchemaCopyWithImpl<_ModuleFieldSchema>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ModuleFieldSchemaToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ModuleFieldSchema&&(identical(other.key, key) || other.key == key)&&(identical(other.label, label) || other.label == label)&&(identical(other.type, type) || other.type == type)&&(identical(other.required, required) || other.required == required)&&(identical(other.defaultValue, defaultValue) || other.defaultValue == defaultValue)&&const DeepCollectionEquality().equals(other.options, _options));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,key,label,type,required,defaultValue,const DeepCollectionEquality().hash(_options));
}

@override
String toString() {
    return 'ModuleFieldSchema(key: $key, label: $label, type: $type, required: $required, defaultValue: $defaultValue, options: $options)';
}


}

/// @nodoc
abstract mixin class _$ModuleFieldSchemaCopyWith<$Res> implements $ModuleFieldSchemaCopyWith<$Res> {
  factory _$ModuleFieldSchemaCopyWith(_ModuleFieldSchema value, $Res Function(_ModuleFieldSchema) _then) = __$ModuleFieldSchemaCopyWithImpl;
@override @useResult
$Res call({
 String key, String label, ModuleFieldType type, bool required, String? defaultValue, List<String> options
});




}
/// @nodoc
class __$ModuleFieldSchemaCopyWithImpl<$Res>
    implements _$ModuleFieldSchemaCopyWith<$Res> {
  __$ModuleFieldSchemaCopyWithImpl(this._self, this._then);

  final _ModuleFieldSchema _self;
  final $Res Function(_ModuleFieldSchema) _then;

/// Create a copy of ModuleFieldSchema
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? label = null,Object? type = null,Object? required = null,Object? defaultValue = freezed,Object? options = null,}) {
  return _then(_ModuleFieldSchema(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as ModuleFieldType,required: null == required ? _self.required : required // ignore: cast_nullable_to_non_nullable
as bool,defaultValue: freezed == defaultValue ? _self.defaultValue : defaultValue // ignore: cast_nullable_to_non_nullable
as String?,options: null == options ? _self._options : options // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$DevelopmentModuleDefinition {

 String get id; String get name; String get description; List<ModuleFieldSchema> get fields; List<String> get supportedActions;
/// Create a copy of DevelopmentModuleDefinition
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DevelopmentModuleDefinitionCopyWith<DevelopmentModuleDefinition> get copyWith => _$DevelopmentModuleDefinitionCopyWithImpl<DevelopmentModuleDefinition>(this as DevelopmentModuleDefinition, _$identity);

  /// Serializes this DevelopmentModuleDefinition to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as DevelopmentModuleDefinition;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DevelopmentModuleDefinition&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.description, _this.description) || other.description == _this.description)&&const DeepCollectionEquality().equals(other.fields, _this.fields)&&const DeepCollectionEquality().equals(other.supportedActions, _this.supportedActions));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as DevelopmentModuleDefinition;
  return Object.hash(runtimeType,_this.id,_this.name,_this.description,const DeepCollectionEquality().hash(_this.fields),const DeepCollectionEquality().hash(_this.supportedActions));
}

@override
String toString() {
  final _this = this as DevelopmentModuleDefinition;
  return 'DevelopmentModuleDefinition(id: ${_this.id}, name: ${_this.name}, description: ${_this.description}, fields: ${_this.fields}, supportedActions: ${_this.supportedActions})';
}


}

/// @nodoc
abstract mixin class $DevelopmentModuleDefinitionCopyWith<$Res>  {
  factory $DevelopmentModuleDefinitionCopyWith(DevelopmentModuleDefinition value, $Res Function(DevelopmentModuleDefinition) _then) = _$DevelopmentModuleDefinitionCopyWithImpl;
@useResult
$Res call({
 String id, String name, String description, List<ModuleFieldSchema> fields, List<String> supportedActions
});




}
/// @nodoc
class _$DevelopmentModuleDefinitionCopyWithImpl<$Res>
    implements $DevelopmentModuleDefinitionCopyWith<$Res> {
  _$DevelopmentModuleDefinitionCopyWithImpl(this._self, this._then);

  final DevelopmentModuleDefinition _self;
  final $Res Function(DevelopmentModuleDefinition) _then;

/// Create a copy of DevelopmentModuleDefinition
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? description = null,Object? fields = null,Object? supportedActions = null,}) {
  return _then(DevelopmentModuleDefinition(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,fields: null == fields ? _self.fields : fields // ignore: cast_nullable_to_non_nullable
as List<ModuleFieldSchema>,supportedActions: null == supportedActions ? _self.supportedActions : supportedActions // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [DevelopmentModuleDefinition].
extension DevelopmentModuleDefinitionPatterns on DevelopmentModuleDefinition {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DevelopmentModuleDefinition value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DevelopmentModuleDefinition() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DevelopmentModuleDefinition value)  $default,){
final _that = this;
switch (_that) {
case _DevelopmentModuleDefinition():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DevelopmentModuleDefinition value)?  $default,){
final _that = this;
switch (_that) {
case _DevelopmentModuleDefinition() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String description,  List<ModuleFieldSchema> fields,  List<String> supportedActions)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DevelopmentModuleDefinition() when $default != null:
return $default(_that.id,_that.name,_that.description,_that.fields,_that.supportedActions);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String description,  List<ModuleFieldSchema> fields,  List<String> supportedActions)  $default,) {final _that = this;
switch (_that) {
case _DevelopmentModuleDefinition():
return $default(_that.id,_that.name,_that.description,_that.fields,_that.supportedActions);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String description,  List<ModuleFieldSchema> fields,  List<String> supportedActions)?  $default,) {final _that = this;
switch (_that) {
case _DevelopmentModuleDefinition() when $default != null:
return $default(_that.id,_that.name,_that.description,_that.fields,_that.supportedActions);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DevelopmentModuleDefinition implements DevelopmentModuleDefinition {
  const _DevelopmentModuleDefinition({required this.id, required this.name, required this.description,  List<ModuleFieldSchema> fields = const <ModuleFieldSchema>[],  List<String> supportedActions = const <String>[]}): _fields = fields,_supportedActions = supportedActions;
  factory _DevelopmentModuleDefinition.fromJson(Map<String, dynamic> json) => _$DevelopmentModuleDefinitionFromJson(json);

@override final  String id;
@override final  String name;
@override final  String description;
 final  List<ModuleFieldSchema> _fields;
@override@JsonKey() List<ModuleFieldSchema> get fields {
  if (_fields is EqualUnmodifiableListView) return _fields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_fields);
}

 final  List<String> _supportedActions;
@override@JsonKey() List<String> get supportedActions {
  if (_supportedActions is EqualUnmodifiableListView) return _supportedActions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_supportedActions);
}


/// Create a copy of DevelopmentModuleDefinition
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DevelopmentModuleDefinitionCopyWith<_DevelopmentModuleDefinition> get copyWith => __$DevelopmentModuleDefinitionCopyWithImpl<_DevelopmentModuleDefinition>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DevelopmentModuleDefinitionToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _DevelopmentModuleDefinition&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.description, description) || other.description == description)&&const DeepCollectionEquality().equals(other.fields, _fields)&&const DeepCollectionEquality().equals(other.supportedActions, _supportedActions));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,description,const DeepCollectionEquality().hash(_fields),const DeepCollectionEquality().hash(_supportedActions));
}

@override
String toString() {
    return 'DevelopmentModuleDefinition(id: $id, name: $name, description: $description, fields: $fields, supportedActions: $supportedActions)';
}


}

/// @nodoc
abstract mixin class _$DevelopmentModuleDefinitionCopyWith<$Res> implements $DevelopmentModuleDefinitionCopyWith<$Res> {
  factory _$DevelopmentModuleDefinitionCopyWith(_DevelopmentModuleDefinition value, $Res Function(_DevelopmentModuleDefinition) _then) = __$DevelopmentModuleDefinitionCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String description, List<ModuleFieldSchema> fields, List<String> supportedActions
});




}
/// @nodoc
class __$DevelopmentModuleDefinitionCopyWithImpl<$Res>
    implements _$DevelopmentModuleDefinitionCopyWith<$Res> {
  __$DevelopmentModuleDefinitionCopyWithImpl(this._self, this._then);

  final _DevelopmentModuleDefinition _self;
  final $Res Function(_DevelopmentModuleDefinition) _then;

/// Create a copy of DevelopmentModuleDefinition
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? description = null,Object? fields = null,Object? supportedActions = null,}) {
  return _then(_DevelopmentModuleDefinition(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,fields: null == fields ? _self._fields : fields // ignore: cast_nullable_to_non_nullable
as List<ModuleFieldSchema>,supportedActions: null == supportedActions ? _self._supportedActions : supportedActions // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$TargetDeviceInfo {

 String get id; String get name; String get targetPlatform; bool get isEmulator;
/// Create a copy of TargetDeviceInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TargetDeviceInfoCopyWith<TargetDeviceInfo> get copyWith => _$TargetDeviceInfoCopyWithImpl<TargetDeviceInfo>(this as TargetDeviceInfo, _$identity);

  /// Serializes this TargetDeviceInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as TargetDeviceInfo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TargetDeviceInfo&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.targetPlatform, _this.targetPlatform) || other.targetPlatform == _this.targetPlatform)&&(identical(other.isEmulator, _this.isEmulator) || other.isEmulator == _this.isEmulator));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as TargetDeviceInfo;
  return Object.hash(runtimeType,_this.id,_this.name,_this.targetPlatform,_this.isEmulator);
}

@override
String toString() {
  final _this = this as TargetDeviceInfo;
  return 'TargetDeviceInfo(id: ${_this.id}, name: ${_this.name}, targetPlatform: ${_this.targetPlatform}, isEmulator: ${_this.isEmulator})';
}


}

/// @nodoc
abstract mixin class $TargetDeviceInfoCopyWith<$Res>  {
  factory $TargetDeviceInfoCopyWith(TargetDeviceInfo value, $Res Function(TargetDeviceInfo) _then) = _$TargetDeviceInfoCopyWithImpl;
@useResult
$Res call({
 String id, String name, String targetPlatform, bool isEmulator
});




}
/// @nodoc
class _$TargetDeviceInfoCopyWithImpl<$Res>
    implements $TargetDeviceInfoCopyWith<$Res> {
  _$TargetDeviceInfoCopyWithImpl(this._self, this._then);

  final TargetDeviceInfo _self;
  final $Res Function(TargetDeviceInfo) _then;

/// Create a copy of TargetDeviceInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? targetPlatform = null,Object? isEmulator = null,}) {
  return _then(TargetDeviceInfo(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,targetPlatform: null == targetPlatform ? _self.targetPlatform : targetPlatform // ignore: cast_nullable_to_non_nullable
as String,isEmulator: null == isEmulator ? _self.isEmulator : isEmulator // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [TargetDeviceInfo].
extension TargetDeviceInfoPatterns on TargetDeviceInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TargetDeviceInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TargetDeviceInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TargetDeviceInfo value)  $default,){
final _that = this;
switch (_that) {
case _TargetDeviceInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TargetDeviceInfo value)?  $default,){
final _that = this;
switch (_that) {
case _TargetDeviceInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String targetPlatform,  bool isEmulator)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TargetDeviceInfo() when $default != null:
return $default(_that.id,_that.name,_that.targetPlatform,_that.isEmulator);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String targetPlatform,  bool isEmulator)  $default,) {final _that = this;
switch (_that) {
case _TargetDeviceInfo():
return $default(_that.id,_that.name,_that.targetPlatform,_that.isEmulator);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String targetPlatform,  bool isEmulator)?  $default,) {final _that = this;
switch (_that) {
case _TargetDeviceInfo() when $default != null:
return $default(_that.id,_that.name,_that.targetPlatform,_that.isEmulator);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TargetDeviceInfo implements TargetDeviceInfo {
  const _TargetDeviceInfo({required this.id, required this.name, required this.targetPlatform, this.isEmulator = false});
  factory _TargetDeviceInfo.fromJson(Map<String, dynamic> json) => _$TargetDeviceInfoFromJson(json);

@override final  String id;
@override final  String name;
@override final  String targetPlatform;
@override@JsonKey() final  bool isEmulator;

/// Create a copy of TargetDeviceInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TargetDeviceInfoCopyWith<_TargetDeviceInfo> get copyWith => __$TargetDeviceInfoCopyWithImpl<_TargetDeviceInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TargetDeviceInfoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TargetDeviceInfo&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.targetPlatform, targetPlatform) || other.targetPlatform == targetPlatform)&&(identical(other.isEmulator, isEmulator) || other.isEmulator == isEmulator));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,targetPlatform,isEmulator);
}

@override
String toString() {
    return 'TargetDeviceInfo(id: $id, name: $name, targetPlatform: $targetPlatform, isEmulator: $isEmulator)';
}


}

/// @nodoc
abstract mixin class _$TargetDeviceInfoCopyWith<$Res> implements $TargetDeviceInfoCopyWith<$Res> {
  factory _$TargetDeviceInfoCopyWith(_TargetDeviceInfo value, $Res Function(_TargetDeviceInfo) _then) = __$TargetDeviceInfoCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String targetPlatform, bool isEmulator
});




}
/// @nodoc
class __$TargetDeviceInfoCopyWithImpl<$Res>
    implements _$TargetDeviceInfoCopyWith<$Res> {
  __$TargetDeviceInfoCopyWithImpl(this._self, this._then);

  final _TargetDeviceInfo _self;
  final $Res Function(_TargetDeviceInfo) _then;

/// Create a copy of TargetDeviceInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? targetPlatform = null,Object? isEmulator = null,}) {
  return _then(_TargetDeviceInfo(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,targetPlatform: null == targetPlatform ? _self.targetPlatform : targetPlatform // ignore: cast_nullable_to_non_nullable
as String,isEmulator: null == isEmulator ? _self.isEmulator : isEmulator // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
