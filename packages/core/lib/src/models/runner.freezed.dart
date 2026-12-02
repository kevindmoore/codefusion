// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'runner.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$RunnerConfig {

 String get id; String get projectId; String get name; String get executable; List<String> get arguments; String? get workingDirectory; Map<String, String> get environment; String get moduleId; int? get timeoutSeconds;
/// Create a copy of RunnerConfig
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RunnerConfigCopyWith<RunnerConfig> get copyWith => _$RunnerConfigCopyWithImpl<RunnerConfig>(this as RunnerConfig, _$identity);

  /// Serializes this RunnerConfig to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as RunnerConfig;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RunnerConfig&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.projectId, _this.projectId) || other.projectId == _this.projectId)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.executable, _this.executable) || other.executable == _this.executable)&&const DeepCollectionEquality().equals(other.arguments, _this.arguments)&&(identical(other.workingDirectory, _this.workingDirectory) || other.workingDirectory == _this.workingDirectory)&&const DeepCollectionEquality().equals(other.environment, _this.environment)&&(identical(other.moduleId, _this.moduleId) || other.moduleId == _this.moduleId)&&(identical(other.timeoutSeconds, _this.timeoutSeconds) || other.timeoutSeconds == _this.timeoutSeconds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as RunnerConfig;
  return Object.hash(runtimeType,_this.id,_this.projectId,_this.name,_this.executable,const DeepCollectionEquality().hash(_this.arguments),_this.workingDirectory,const DeepCollectionEquality().hash(_this.environment),_this.moduleId,_this.timeoutSeconds);
}

@override
String toString() {
  final _this = this as RunnerConfig;
  return 'RunnerConfig(id: ${_this.id}, projectId: ${_this.projectId}, name: ${_this.name}, executable: ${_this.executable}, arguments: ${_this.arguments}, workingDirectory: ${_this.workingDirectory}, environment: ${_this.environment}, moduleId: ${_this.moduleId}, timeoutSeconds: ${_this.timeoutSeconds})';
}


}

/// @nodoc
abstract mixin class $RunnerConfigCopyWith<$Res>  {
  factory $RunnerConfigCopyWith(RunnerConfig value, $Res Function(RunnerConfig) _then) = _$RunnerConfigCopyWithImpl;
@useResult
$Res call({
 String id, String projectId, String name, String executable, List<String> arguments, String? workingDirectory, Map<String, String> environment, String moduleId, int? timeoutSeconds
});




}
/// @nodoc
class _$RunnerConfigCopyWithImpl<$Res>
    implements $RunnerConfigCopyWith<$Res> {
  _$RunnerConfigCopyWithImpl(this._self, this._then);

  final RunnerConfig _self;
  final $Res Function(RunnerConfig) _then;

/// Create a copy of RunnerConfig
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? projectId = null,Object? name = null,Object? executable = null,Object? arguments = null,Object? workingDirectory = freezed,Object? environment = null,Object? moduleId = null,Object? timeoutSeconds = freezed,}) {
  return _then(RunnerConfig(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,projectId: null == projectId ? _self.projectId : projectId // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,executable: null == executable ? _self.executable : executable // ignore: cast_nullable_to_non_nullable
as String,arguments: null == arguments ? _self.arguments : arguments // ignore: cast_nullable_to_non_nullable
as List<String>,workingDirectory: freezed == workingDirectory ? _self.workingDirectory : workingDirectory // ignore: cast_nullable_to_non_nullable
as String?,environment: null == environment ? _self.environment : environment // ignore: cast_nullable_to_non_nullable
as Map<String, String>,moduleId: null == moduleId ? _self.moduleId : moduleId // ignore: cast_nullable_to_non_nullable
as String,timeoutSeconds: freezed == timeoutSeconds ? _self.timeoutSeconds : timeoutSeconds // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [RunnerConfig].
extension RunnerConfigPatterns on RunnerConfig {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RunnerConfig value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RunnerConfig() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RunnerConfig value)  $default,){
final _that = this;
switch (_that) {
case _RunnerConfig():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RunnerConfig value)?  $default,){
final _that = this;
switch (_that) {
case _RunnerConfig() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String projectId,  String name,  String executable,  List<String> arguments,  String? workingDirectory,  Map<String, String> environment,  String moduleId,  int? timeoutSeconds)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RunnerConfig() when $default != null:
return $default(_that.id,_that.projectId,_that.name,_that.executable,_that.arguments,_that.workingDirectory,_that.environment,_that.moduleId,_that.timeoutSeconds);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String projectId,  String name,  String executable,  List<String> arguments,  String? workingDirectory,  Map<String, String> environment,  String moduleId,  int? timeoutSeconds)  $default,) {final _that = this;
switch (_that) {
case _RunnerConfig():
return $default(_that.id,_that.projectId,_that.name,_that.executable,_that.arguments,_that.workingDirectory,_that.environment,_that.moduleId,_that.timeoutSeconds);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String projectId,  String name,  String executable,  List<String> arguments,  String? workingDirectory,  Map<String, String> environment,  String moduleId,  int? timeoutSeconds)?  $default,) {final _that = this;
switch (_that) {
case _RunnerConfig() when $default != null:
return $default(_that.id,_that.projectId,_that.name,_that.executable,_that.arguments,_that.workingDirectory,_that.environment,_that.moduleId,_that.timeoutSeconds);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RunnerConfig implements RunnerConfig {
  const _RunnerConfig({required this.id, required this.projectId, required this.name, required this.executable,  List<String> arguments = const <String>[], this.workingDirectory,  Map<String, String> environment = const <String, String>{}, this.moduleId = 'custom', this.timeoutSeconds}): _arguments = arguments,_environment = environment;
  factory _RunnerConfig.fromJson(Map<String, dynamic> json) => _$RunnerConfigFromJson(json);

@override final  String id;
@override final  String projectId;
@override final  String name;
@override final  String executable;
 final  List<String> _arguments;
@override@JsonKey() List<String> get arguments {
  if (_arguments is EqualUnmodifiableListView) return _arguments;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_arguments);
}

@override final  String? workingDirectory;
 final  Map<String, String> _environment;
@override@JsonKey() Map<String, String> get environment {
  if (_environment is EqualUnmodifiableMapView) return _environment;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_environment);
}

@override@JsonKey() final  String moduleId;
@override final  int? timeoutSeconds;

/// Create a copy of RunnerConfig
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RunnerConfigCopyWith<_RunnerConfig> get copyWith => __$RunnerConfigCopyWithImpl<_RunnerConfig>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RunnerConfigToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RunnerConfig&&(identical(other.id, id) || other.id == id)&&(identical(other.projectId, projectId) || other.projectId == projectId)&&(identical(other.name, name) || other.name == name)&&(identical(other.executable, executable) || other.executable == executable)&&const DeepCollectionEquality().equals(other.arguments, _arguments)&&(identical(other.workingDirectory, workingDirectory) || other.workingDirectory == workingDirectory)&&const DeepCollectionEquality().equals(other.environment, _environment)&&(identical(other.moduleId, moduleId) || other.moduleId == moduleId)&&(identical(other.timeoutSeconds, timeoutSeconds) || other.timeoutSeconds == timeoutSeconds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,projectId,name,executable,const DeepCollectionEquality().hash(_arguments),workingDirectory,const DeepCollectionEquality().hash(_environment),moduleId,timeoutSeconds);
}

@override
String toString() {
    return 'RunnerConfig(id: $id, projectId: $projectId, name: $name, executable: $executable, arguments: $arguments, workingDirectory: $workingDirectory, environment: $environment, moduleId: $moduleId, timeoutSeconds: $timeoutSeconds)';
}


}

/// @nodoc
abstract mixin class _$RunnerConfigCopyWith<$Res> implements $RunnerConfigCopyWith<$Res> {
  factory _$RunnerConfigCopyWith(_RunnerConfig value, $Res Function(_RunnerConfig) _then) = __$RunnerConfigCopyWithImpl;
@override @useResult
$Res call({
 String id, String projectId, String name, String executable, List<String> arguments, String? workingDirectory, Map<String, String> environment, String moduleId, int? timeoutSeconds
});




}
/// @nodoc
class __$RunnerConfigCopyWithImpl<$Res>
    implements _$RunnerConfigCopyWith<$Res> {
  __$RunnerConfigCopyWithImpl(this._self, this._then);

  final _RunnerConfig _self;
  final $Res Function(_RunnerConfig) _then;

/// Create a copy of RunnerConfig
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? projectId = null,Object? name = null,Object? executable = null,Object? arguments = null,Object? workingDirectory = freezed,Object? environment = null,Object? moduleId = null,Object? timeoutSeconds = freezed,}) {
  return _then(_RunnerConfig(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,projectId: null == projectId ? _self.projectId : projectId // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,executable: null == executable ? _self.executable : executable // ignore: cast_nullable_to_non_nullable
as String,arguments: null == arguments ? _self._arguments : arguments // ignore: cast_nullable_to_non_nullable
as List<String>,workingDirectory: freezed == workingDirectory ? _self.workingDirectory : workingDirectory // ignore: cast_nullable_to_non_nullable
as String?,environment: null == environment ? _self._environment : environment // ignore: cast_nullable_to_non_nullable
as Map<String, String>,moduleId: null == moduleId ? _self.moduleId : moduleId // ignore: cast_nullable_to_non_nullable
as String,timeoutSeconds: freezed == timeoutSeconds ? _self.timeoutSeconds : timeoutSeconds // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}


/// @nodoc
mixin _$ProcessLogEvent {

 String get processId; bool get isError; String get line; DateTime get timestamp;
/// Create a copy of ProcessLogEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProcessLogEventCopyWith<ProcessLogEvent> get copyWith => _$ProcessLogEventCopyWithImpl<ProcessLogEvent>(this as ProcessLogEvent, _$identity);

  /// Serializes this ProcessLogEvent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ProcessLogEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProcessLogEvent&&(identical(other.processId, _this.processId) || other.processId == _this.processId)&&(identical(other.isError, _this.isError) || other.isError == _this.isError)&&(identical(other.line, _this.line) || other.line == _this.line)&&(identical(other.timestamp, _this.timestamp) || other.timestamp == _this.timestamp));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ProcessLogEvent;
  return Object.hash(runtimeType,_this.processId,_this.isError,_this.line,_this.timestamp);
}

@override
String toString() {
  final _this = this as ProcessLogEvent;
  return 'ProcessLogEvent(processId: ${_this.processId}, isError: ${_this.isError}, line: ${_this.line}, timestamp: ${_this.timestamp})';
}


}

/// @nodoc
abstract mixin class $ProcessLogEventCopyWith<$Res>  {
  factory $ProcessLogEventCopyWith(ProcessLogEvent value, $Res Function(ProcessLogEvent) _then) = _$ProcessLogEventCopyWithImpl;
@useResult
$Res call({
 String processId, bool isError, String line, DateTime timestamp
});




}
/// @nodoc
class _$ProcessLogEventCopyWithImpl<$Res>
    implements $ProcessLogEventCopyWith<$Res> {
  _$ProcessLogEventCopyWithImpl(this._self, this._then);

  final ProcessLogEvent _self;
  final $Res Function(ProcessLogEvent) _then;

/// Create a copy of ProcessLogEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? processId = null,Object? isError = null,Object? line = null,Object? timestamp = null,}) {
  return _then(ProcessLogEvent(
processId: null == processId ? _self.processId : processId // ignore: cast_nullable_to_non_nullable
as String,isError: null == isError ? _self.isError : isError // ignore: cast_nullable_to_non_nullable
as bool,line: null == line ? _self.line : line // ignore: cast_nullable_to_non_nullable
as String,timestamp: null == timestamp ? _self.timestamp : timestamp // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [ProcessLogEvent].
extension ProcessLogEventPatterns on ProcessLogEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProcessLogEvent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProcessLogEvent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProcessLogEvent value)  $default,){
final _that = this;
switch (_that) {
case _ProcessLogEvent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProcessLogEvent value)?  $default,){
final _that = this;
switch (_that) {
case _ProcessLogEvent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String processId,  bool isError,  String line,  DateTime timestamp)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProcessLogEvent() when $default != null:
return $default(_that.processId,_that.isError,_that.line,_that.timestamp);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String processId,  bool isError,  String line,  DateTime timestamp)  $default,) {final _that = this;
switch (_that) {
case _ProcessLogEvent():
return $default(_that.processId,_that.isError,_that.line,_that.timestamp);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String processId,  bool isError,  String line,  DateTime timestamp)?  $default,) {final _that = this;
switch (_that) {
case _ProcessLogEvent() when $default != null:
return $default(_that.processId,_that.isError,_that.line,_that.timestamp);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ProcessLogEvent implements ProcessLogEvent {
  const _ProcessLogEvent({required this.processId, required this.isError, required this.line, required this.timestamp});
  factory _ProcessLogEvent.fromJson(Map<String, dynamic> json) => _$ProcessLogEventFromJson(json);

@override final  String processId;
@override final  bool isError;
@override final  String line;
@override final  DateTime timestamp;

/// Create a copy of ProcessLogEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProcessLogEventCopyWith<_ProcessLogEvent> get copyWith => __$ProcessLogEventCopyWithImpl<_ProcessLogEvent>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ProcessLogEventToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProcessLogEvent&&(identical(other.processId, processId) || other.processId == processId)&&(identical(other.isError, isError) || other.isError == isError)&&(identical(other.line, line) || other.line == line)&&(identical(other.timestamp, timestamp) || other.timestamp == timestamp));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,processId,isError,line,timestamp);
}

@override
String toString() {
    return 'ProcessLogEvent(processId: $processId, isError: $isError, line: $line, timestamp: $timestamp)';
}


}

/// @nodoc
abstract mixin class _$ProcessLogEventCopyWith<$Res> implements $ProcessLogEventCopyWith<$Res> {
  factory _$ProcessLogEventCopyWith(_ProcessLogEvent value, $Res Function(_ProcessLogEvent) _then) = __$ProcessLogEventCopyWithImpl;
@override @useResult
$Res call({
 String processId, bool isError, String line, DateTime timestamp
});




}
/// @nodoc
class __$ProcessLogEventCopyWithImpl<$Res>
    implements _$ProcessLogEventCopyWith<$Res> {
  __$ProcessLogEventCopyWithImpl(this._self, this._then);

  final _ProcessLogEvent _self;
  final $Res Function(_ProcessLogEvent) _then;

/// Create a copy of ProcessLogEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? processId = null,Object? isError = null,Object? line = null,Object? timestamp = null,}) {
  return _then(_ProcessLogEvent(
processId: null == processId ? _self.processId : processId // ignore: cast_nullable_to_non_nullable
as String,isError: null == isError ? _self.isError : isError // ignore: cast_nullable_to_non_nullable
as bool,line: null == line ? _self.line : line // ignore: cast_nullable_to_non_nullable
as String,timestamp: null == timestamp ? _self.timestamp : timestamp // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
