// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'stats_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$SeasonOption {

 int get id; String get label; bool get isActive;
/// Create a copy of SeasonOption
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SeasonOptionCopyWith<SeasonOption> get copyWith => _$SeasonOptionCopyWithImpl<SeasonOption>(this as SeasonOption, _$identity);

  /// Serializes this SeasonOption to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SeasonOption&&(identical(other.id, id) || other.id == id)&&(identical(other.label, label) || other.label == label)&&(identical(other.isActive, isActive) || other.isActive == isActive));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,label,isActive);

@override
String toString() {
  return 'SeasonOption(id: $id, label: $label, isActive: $isActive)';
}


}

/// @nodoc
abstract mixin class $SeasonOptionCopyWith<$Res>  {
  factory $SeasonOptionCopyWith(SeasonOption value, $Res Function(SeasonOption) _then) = _$SeasonOptionCopyWithImpl;
@useResult
$Res call({
 int id, String label, bool isActive
});




}
/// @nodoc
class _$SeasonOptionCopyWithImpl<$Res>
    implements $SeasonOptionCopyWith<$Res> {
  _$SeasonOptionCopyWithImpl(this._self, this._then);

  final SeasonOption _self;
  final $Res Function(SeasonOption) _then;

/// Create a copy of SeasonOption
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? label = null,Object? isActive = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [SeasonOption].
extension SeasonOptionPatterns on SeasonOption {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SeasonOption value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SeasonOption() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SeasonOption value)  $default,){
final _that = this;
switch (_that) {
case _SeasonOption():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SeasonOption value)?  $default,){
final _that = this;
switch (_that) {
case _SeasonOption() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  String label,  bool isActive)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SeasonOption() when $default != null:
return $default(_that.id,_that.label,_that.isActive);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  String label,  bool isActive)  $default,) {final _that = this;
switch (_that) {
case _SeasonOption():
return $default(_that.id,_that.label,_that.isActive);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  String label,  bool isActive)?  $default,) {final _that = this;
switch (_that) {
case _SeasonOption() when $default != null:
return $default(_that.id,_that.label,_that.isActive);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SeasonOption implements SeasonOption {
  const _SeasonOption({required this.id, this.label = '', this.isActive = false});
  factory _SeasonOption.fromJson(Map<String, dynamic> json) => _$SeasonOptionFromJson(json);

@override final  int id;
@override@JsonKey() final  String label;
@override@JsonKey() final  bool isActive;

/// Create a copy of SeasonOption
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SeasonOptionCopyWith<_SeasonOption> get copyWith => __$SeasonOptionCopyWithImpl<_SeasonOption>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SeasonOptionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _SeasonOption&&(identical(other.id, id) || other.id == id)&&(identical(other.label, label) || other.label == label)&&(identical(other.isActive, isActive) || other.isActive == isActive));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,label,isActive);

@override
String toString() {
  return 'SeasonOption(id: $id, label: $label, isActive: $isActive)';
}


}

/// @nodoc
abstract mixin class _$SeasonOptionCopyWith<$Res> implements $SeasonOptionCopyWith<$Res> {
  factory _$SeasonOptionCopyWith(_SeasonOption value, $Res Function(_SeasonOption) _then) = __$SeasonOptionCopyWithImpl;
@override @useResult
$Res call({
 int id, String label, bool isActive
});




}
/// @nodoc
class __$SeasonOptionCopyWithImpl<$Res>
    implements _$SeasonOptionCopyWith<$Res> {
  __$SeasonOptionCopyWithImpl(this._self, this._then);

  final _SeasonOption _self;
  final $Res Function(_SeasonOption) _then;

/// Create a copy of SeasonOption
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? label = null,Object? isActive = null,}) {
  return _then(_SeasonOption(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$StatsTitle {

 String get key; String get icon; String get label;
/// Create a copy of StatsTitle
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StatsTitleCopyWith<StatsTitle> get copyWith => _$StatsTitleCopyWithImpl<StatsTitle>(this as StatsTitle, _$identity);

  /// Serializes this StatsTitle to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StatsTitle&&(identical(other.key, key) || other.key == key)&&(identical(other.icon, icon) || other.icon == icon)&&(identical(other.label, label) || other.label == label));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,key,icon,label);

@override
String toString() {
  return 'StatsTitle(key: $key, icon: $icon, label: $label)';
}


}

/// @nodoc
abstract mixin class $StatsTitleCopyWith<$Res>  {
  factory $StatsTitleCopyWith(StatsTitle value, $Res Function(StatsTitle) _then) = _$StatsTitleCopyWithImpl;
@useResult
$Res call({
 String key, String icon, String label
});




}
/// @nodoc
class _$StatsTitleCopyWithImpl<$Res>
    implements $StatsTitleCopyWith<$Res> {
  _$StatsTitleCopyWithImpl(this._self, this._then);

  final StatsTitle _self;
  final $Res Function(StatsTitle) _then;

/// Create a copy of StatsTitle
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? icon = null,Object? label = null,}) {
  return _then(_self.copyWith(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,icon: null == icon ? _self.icon : icon // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [StatsTitle].
extension StatsTitlePatterns on StatsTitle {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StatsTitle value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StatsTitle() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StatsTitle value)  $default,){
final _that = this;
switch (_that) {
case _StatsTitle():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StatsTitle value)?  $default,){
final _that = this;
switch (_that) {
case _StatsTitle() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key,  String icon,  String label)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StatsTitle() when $default != null:
return $default(_that.key,_that.icon,_that.label);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key,  String icon,  String label)  $default,) {final _that = this;
switch (_that) {
case _StatsTitle():
return $default(_that.key,_that.icon,_that.label);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key,  String icon,  String label)?  $default,) {final _that = this;
switch (_that) {
case _StatsTitle() when $default != null:
return $default(_that.key,_that.icon,_that.label);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StatsTitle implements StatsTitle {
  const _StatsTitle({this.key = '', this.icon = '', this.label = ''});
  factory _StatsTitle.fromJson(Map<String, dynamic> json) => _$StatsTitleFromJson(json);

@override@JsonKey() final  String key;
@override@JsonKey() final  String icon;
@override@JsonKey() final  String label;

/// Create a copy of StatsTitle
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StatsTitleCopyWith<_StatsTitle> get copyWith => __$StatsTitleCopyWithImpl<_StatsTitle>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StatsTitleToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StatsTitle&&(identical(other.key, key) || other.key == key)&&(identical(other.icon, icon) || other.icon == icon)&&(identical(other.label, label) || other.label == label));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,key,icon,label);

@override
String toString() {
  return 'StatsTitle(key: $key, icon: $icon, label: $label)';
}


}

/// @nodoc
abstract mixin class _$StatsTitleCopyWith<$Res> implements $StatsTitleCopyWith<$Res> {
  factory _$StatsTitleCopyWith(_StatsTitle value, $Res Function(_StatsTitle) _then) = __$StatsTitleCopyWithImpl;
@override @useResult
$Res call({
 String key, String icon, String label
});




}
/// @nodoc
class __$StatsTitleCopyWithImpl<$Res>
    implements _$StatsTitleCopyWith<$Res> {
  __$StatsTitleCopyWithImpl(this._self, this._then);

  final _StatsTitle _self;
  final $Res Function(_StatsTitle) _then;

/// Create a copy of StatsTitle
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? icon = null,Object? label = null,}) {
  return _then(_StatsTitle(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,icon: null == icon ? _self.icon : icon // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$StatsRow {

@asInt int get playerId; String get name;@asIntOrNull int? get shirtNumber; String? get position; String? get avatarUrl;@asDouble double get attendanceRate;@asDouble double get attendanceMatchRate;@asDouble double get attendanceTrainingRate;@asInt int get minutes;@asInt int get goals;@asInt int get assists;@asInt int get yellow;@asInt int get red;@asInt int get matchesPlayed;/// Wedstrijden (met opstelling) waarbij de speler er was of speelde.
@asInt int get matchesPresent;/// `minutes / matches_present`, afgerond; `0` zonder aanwezige wedstrijd.
@asInt int get minutesPerMatch;@asInt int get flagMinutes;@asInt int get flagShifts; List<StatsTitle> get titles;@asInt int get trainingPoints;/// Antwoord op de laatste 5 wedstrijden en trainingen, oud → nieuw.
 List<StatsFormEntry> get recentForm;
/// Create a copy of StatsRow
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StatsRowCopyWith<StatsRow> get copyWith => _$StatsRowCopyWithImpl<StatsRow>(this as StatsRow, _$identity);

  /// Serializes this StatsRow to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StatsRow&&(identical(other.playerId, playerId) || other.playerId == playerId)&&(identical(other.name, name) || other.name == name)&&(identical(other.shirtNumber, shirtNumber) || other.shirtNumber == shirtNumber)&&(identical(other.position, position) || other.position == position)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.attendanceRate, attendanceRate) || other.attendanceRate == attendanceRate)&&(identical(other.attendanceMatchRate, attendanceMatchRate) || other.attendanceMatchRate == attendanceMatchRate)&&(identical(other.attendanceTrainingRate, attendanceTrainingRate) || other.attendanceTrainingRate == attendanceTrainingRate)&&(identical(other.minutes, minutes) || other.minutes == minutes)&&(identical(other.goals, goals) || other.goals == goals)&&(identical(other.assists, assists) || other.assists == assists)&&(identical(other.yellow, yellow) || other.yellow == yellow)&&(identical(other.red, red) || other.red == red)&&(identical(other.matchesPlayed, matchesPlayed) || other.matchesPlayed == matchesPlayed)&&(identical(other.matchesPresent, matchesPresent) || other.matchesPresent == matchesPresent)&&(identical(other.minutesPerMatch, minutesPerMatch) || other.minutesPerMatch == minutesPerMatch)&&(identical(other.flagMinutes, flagMinutes) || other.flagMinutes == flagMinutes)&&(identical(other.flagShifts, flagShifts) || other.flagShifts == flagShifts)&&const DeepCollectionEquality().equals(other.titles, titles)&&(identical(other.trainingPoints, trainingPoints) || other.trainingPoints == trainingPoints)&&const DeepCollectionEquality().equals(other.recentForm, recentForm));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,playerId,name,shirtNumber,position,avatarUrl,attendanceRate,attendanceMatchRate,attendanceTrainingRate,minutes,goals,assists,yellow,red,matchesPlayed,matchesPresent,minutesPerMatch,flagMinutes,flagShifts,const DeepCollectionEquality().hash(titles),trainingPoints,const DeepCollectionEquality().hash(recentForm)]);

@override
String toString() {
  return 'StatsRow(playerId: $playerId, name: $name, shirtNumber: $shirtNumber, position: $position, avatarUrl: $avatarUrl, attendanceRate: $attendanceRate, attendanceMatchRate: $attendanceMatchRate, attendanceTrainingRate: $attendanceTrainingRate, minutes: $minutes, goals: $goals, assists: $assists, yellow: $yellow, red: $red, matchesPlayed: $matchesPlayed, matchesPresent: $matchesPresent, minutesPerMatch: $minutesPerMatch, flagMinutes: $flagMinutes, flagShifts: $flagShifts, titles: $titles, trainingPoints: $trainingPoints, recentForm: $recentForm)';
}


}

/// @nodoc
abstract mixin class $StatsRowCopyWith<$Res>  {
  factory $StatsRowCopyWith(StatsRow value, $Res Function(StatsRow) _then) = _$StatsRowCopyWithImpl;
@useResult
$Res call({
@asInt int playerId, String name,@asIntOrNull int? shirtNumber, String? position, String? avatarUrl,@asDouble double attendanceRate,@asDouble double attendanceMatchRate,@asDouble double attendanceTrainingRate,@asInt int minutes,@asInt int goals,@asInt int assists,@asInt int yellow,@asInt int red,@asInt int matchesPlayed,@asInt int matchesPresent,@asInt int minutesPerMatch,@asInt int flagMinutes,@asInt int flagShifts, List<StatsTitle> titles,@asInt int trainingPoints, List<StatsFormEntry> recentForm
});




}
/// @nodoc
class _$StatsRowCopyWithImpl<$Res>
    implements $StatsRowCopyWith<$Res> {
  _$StatsRowCopyWithImpl(this._self, this._then);

  final StatsRow _self;
  final $Res Function(StatsRow) _then;

/// Create a copy of StatsRow
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? playerId = null,Object? name = null,Object? shirtNumber = freezed,Object? position = freezed,Object? avatarUrl = freezed,Object? attendanceRate = null,Object? attendanceMatchRate = null,Object? attendanceTrainingRate = null,Object? minutes = null,Object? goals = null,Object? assists = null,Object? yellow = null,Object? red = null,Object? matchesPlayed = null,Object? matchesPresent = null,Object? minutesPerMatch = null,Object? flagMinutes = null,Object? flagShifts = null,Object? titles = null,Object? trainingPoints = null,Object? recentForm = null,}) {
  return _then(_self.copyWith(
playerId: null == playerId ? _self.playerId : playerId // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,shirtNumber: freezed == shirtNumber ? _self.shirtNumber : shirtNumber // ignore: cast_nullable_to_non_nullable
as int?,position: freezed == position ? _self.position : position // ignore: cast_nullable_to_non_nullable
as String?,avatarUrl: freezed == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String?,attendanceRate: null == attendanceRate ? _self.attendanceRate : attendanceRate // ignore: cast_nullable_to_non_nullable
as double,attendanceMatchRate: null == attendanceMatchRate ? _self.attendanceMatchRate : attendanceMatchRate // ignore: cast_nullable_to_non_nullable
as double,attendanceTrainingRate: null == attendanceTrainingRate ? _self.attendanceTrainingRate : attendanceTrainingRate // ignore: cast_nullable_to_non_nullable
as double,minutes: null == minutes ? _self.minutes : minutes // ignore: cast_nullable_to_non_nullable
as int,goals: null == goals ? _self.goals : goals // ignore: cast_nullable_to_non_nullable
as int,assists: null == assists ? _self.assists : assists // ignore: cast_nullable_to_non_nullable
as int,yellow: null == yellow ? _self.yellow : yellow // ignore: cast_nullable_to_non_nullable
as int,red: null == red ? _self.red : red // ignore: cast_nullable_to_non_nullable
as int,matchesPlayed: null == matchesPlayed ? _self.matchesPlayed : matchesPlayed // ignore: cast_nullable_to_non_nullable
as int,matchesPresent: null == matchesPresent ? _self.matchesPresent : matchesPresent // ignore: cast_nullable_to_non_nullable
as int,minutesPerMatch: null == minutesPerMatch ? _self.minutesPerMatch : minutesPerMatch // ignore: cast_nullable_to_non_nullable
as int,flagMinutes: null == flagMinutes ? _self.flagMinutes : flagMinutes // ignore: cast_nullable_to_non_nullable
as int,flagShifts: null == flagShifts ? _self.flagShifts : flagShifts // ignore: cast_nullable_to_non_nullable
as int,titles: null == titles ? _self.titles : titles // ignore: cast_nullable_to_non_nullable
as List<StatsTitle>,trainingPoints: null == trainingPoints ? _self.trainingPoints : trainingPoints // ignore: cast_nullable_to_non_nullable
as int,recentForm: null == recentForm ? _self.recentForm : recentForm // ignore: cast_nullable_to_non_nullable
as List<StatsFormEntry>,
  ));
}

}


/// Adds pattern-matching-related methods to [StatsRow].
extension StatsRowPatterns on StatsRow {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StatsRow value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StatsRow() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StatsRow value)  $default,){
final _that = this;
switch (_that) {
case _StatsRow():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StatsRow value)?  $default,){
final _that = this;
switch (_that) {
case _StatsRow() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@asInt  int playerId,  String name, @asIntOrNull  int? shirtNumber,  String? position,  String? avatarUrl, @asDouble  double attendanceRate, @asDouble  double attendanceMatchRate, @asDouble  double attendanceTrainingRate, @asInt  int minutes, @asInt  int goals, @asInt  int assists, @asInt  int yellow, @asInt  int red, @asInt  int matchesPlayed, @asInt  int matchesPresent, @asInt  int minutesPerMatch, @asInt  int flagMinutes, @asInt  int flagShifts,  List<StatsTitle> titles, @asInt  int trainingPoints,  List<StatsFormEntry> recentForm)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StatsRow() when $default != null:
return $default(_that.playerId,_that.name,_that.shirtNumber,_that.position,_that.avatarUrl,_that.attendanceRate,_that.attendanceMatchRate,_that.attendanceTrainingRate,_that.minutes,_that.goals,_that.assists,_that.yellow,_that.red,_that.matchesPlayed,_that.matchesPresent,_that.minutesPerMatch,_that.flagMinutes,_that.flagShifts,_that.titles,_that.trainingPoints,_that.recentForm);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@asInt  int playerId,  String name, @asIntOrNull  int? shirtNumber,  String? position,  String? avatarUrl, @asDouble  double attendanceRate, @asDouble  double attendanceMatchRate, @asDouble  double attendanceTrainingRate, @asInt  int minutes, @asInt  int goals, @asInt  int assists, @asInt  int yellow, @asInt  int red, @asInt  int matchesPlayed, @asInt  int matchesPresent, @asInt  int minutesPerMatch, @asInt  int flagMinutes, @asInt  int flagShifts,  List<StatsTitle> titles, @asInt  int trainingPoints,  List<StatsFormEntry> recentForm)  $default,) {final _that = this;
switch (_that) {
case _StatsRow():
return $default(_that.playerId,_that.name,_that.shirtNumber,_that.position,_that.avatarUrl,_that.attendanceRate,_that.attendanceMatchRate,_that.attendanceTrainingRate,_that.minutes,_that.goals,_that.assists,_that.yellow,_that.red,_that.matchesPlayed,_that.matchesPresent,_that.minutesPerMatch,_that.flagMinutes,_that.flagShifts,_that.titles,_that.trainingPoints,_that.recentForm);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@asInt  int playerId,  String name, @asIntOrNull  int? shirtNumber,  String? position,  String? avatarUrl, @asDouble  double attendanceRate, @asDouble  double attendanceMatchRate, @asDouble  double attendanceTrainingRate, @asInt  int minutes, @asInt  int goals, @asInt  int assists, @asInt  int yellow, @asInt  int red, @asInt  int matchesPlayed, @asInt  int matchesPresent, @asInt  int minutesPerMatch, @asInt  int flagMinutes, @asInt  int flagShifts,  List<StatsTitle> titles, @asInt  int trainingPoints,  List<StatsFormEntry> recentForm)?  $default,) {final _that = this;
switch (_that) {
case _StatsRow() when $default != null:
return $default(_that.playerId,_that.name,_that.shirtNumber,_that.position,_that.avatarUrl,_that.attendanceRate,_that.attendanceMatchRate,_that.attendanceTrainingRate,_that.minutes,_that.goals,_that.assists,_that.yellow,_that.red,_that.matchesPlayed,_that.matchesPresent,_that.minutesPerMatch,_that.flagMinutes,_that.flagShifts,_that.titles,_that.trainingPoints,_that.recentForm);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StatsRow implements StatsRow {
  const _StatsRow({@asInt required this.playerId, this.name = '', @asIntOrNull this.shirtNumber, this.position, this.avatarUrl, @asDouble this.attendanceRate = 0, @asDouble this.attendanceMatchRate = 0, @asDouble this.attendanceTrainingRate = 0, @asInt this.minutes = 0, @asInt this.goals = 0, @asInt this.assists = 0, @asInt this.yellow = 0, @asInt this.red = 0, @asInt this.matchesPlayed = 0, @asInt this.matchesPresent = 0, @asInt this.minutesPerMatch = 0, @asInt this.flagMinutes = 0, @asInt this.flagShifts = 0, final  List<StatsTitle> titles = const <StatsTitle>[], @asInt this.trainingPoints = 0, final  List<StatsFormEntry> recentForm = const <StatsFormEntry>[]}): _titles = titles,_recentForm = recentForm;
  factory _StatsRow.fromJson(Map<String, dynamic> json) => _$StatsRowFromJson(json);

@override@asInt final  int playerId;
@override@JsonKey() final  String name;
@override@asIntOrNull final  int? shirtNumber;
@override final  String? position;
@override final  String? avatarUrl;
@override@asDouble final  double attendanceRate;
@override@asDouble final  double attendanceMatchRate;
@override@asDouble final  double attendanceTrainingRate;
@override@asInt final  int minutes;
@override@asInt final  int goals;
@override@asInt final  int assists;
@override@asInt final  int yellow;
@override@asInt final  int red;
@override@asInt final  int matchesPlayed;
/// Wedstrijden (met opstelling) waarbij de speler er was of speelde.
@override@asInt final  int matchesPresent;
/// `minutes / matches_present`, afgerond; `0` zonder aanwezige wedstrijd.
@override@asInt final  int minutesPerMatch;
@override@asInt final  int flagMinutes;
@override@asInt final  int flagShifts;
 final  List<StatsTitle> _titles;
@override@JsonKey() List<StatsTitle> get titles {
  if (_titles is EqualUnmodifiableListView) return _titles;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_titles);
}

@override@asInt final  int trainingPoints;
/// Antwoord op de laatste 5 wedstrijden en trainingen, oud → nieuw.
 final  List<StatsFormEntry> _recentForm;
/// Antwoord op de laatste 5 wedstrijden en trainingen, oud → nieuw.
@override@JsonKey() List<StatsFormEntry> get recentForm {
  if (_recentForm is EqualUnmodifiableListView) return _recentForm;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_recentForm);
}


/// Create a copy of StatsRow
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StatsRowCopyWith<_StatsRow> get copyWith => __$StatsRowCopyWithImpl<_StatsRow>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StatsRowToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StatsRow&&(identical(other.playerId, playerId) || other.playerId == playerId)&&(identical(other.name, name) || other.name == name)&&(identical(other.shirtNumber, shirtNumber) || other.shirtNumber == shirtNumber)&&(identical(other.position, position) || other.position == position)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.attendanceRate, attendanceRate) || other.attendanceRate == attendanceRate)&&(identical(other.attendanceMatchRate, attendanceMatchRate) || other.attendanceMatchRate == attendanceMatchRate)&&(identical(other.attendanceTrainingRate, attendanceTrainingRate) || other.attendanceTrainingRate == attendanceTrainingRate)&&(identical(other.minutes, minutes) || other.minutes == minutes)&&(identical(other.goals, goals) || other.goals == goals)&&(identical(other.assists, assists) || other.assists == assists)&&(identical(other.yellow, yellow) || other.yellow == yellow)&&(identical(other.red, red) || other.red == red)&&(identical(other.matchesPlayed, matchesPlayed) || other.matchesPlayed == matchesPlayed)&&(identical(other.matchesPresent, matchesPresent) || other.matchesPresent == matchesPresent)&&(identical(other.minutesPerMatch, minutesPerMatch) || other.minutesPerMatch == minutesPerMatch)&&(identical(other.flagMinutes, flagMinutes) || other.flagMinutes == flagMinutes)&&(identical(other.flagShifts, flagShifts) || other.flagShifts == flagShifts)&&const DeepCollectionEquality().equals(other._titles, _titles)&&(identical(other.trainingPoints, trainingPoints) || other.trainingPoints == trainingPoints)&&const DeepCollectionEquality().equals(other._recentForm, _recentForm));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,playerId,name,shirtNumber,position,avatarUrl,attendanceRate,attendanceMatchRate,attendanceTrainingRate,minutes,goals,assists,yellow,red,matchesPlayed,matchesPresent,minutesPerMatch,flagMinutes,flagShifts,const DeepCollectionEquality().hash(_titles),trainingPoints,const DeepCollectionEquality().hash(_recentForm)]);

@override
String toString() {
  return 'StatsRow(playerId: $playerId, name: $name, shirtNumber: $shirtNumber, position: $position, avatarUrl: $avatarUrl, attendanceRate: $attendanceRate, attendanceMatchRate: $attendanceMatchRate, attendanceTrainingRate: $attendanceTrainingRate, minutes: $minutes, goals: $goals, assists: $assists, yellow: $yellow, red: $red, matchesPlayed: $matchesPlayed, matchesPresent: $matchesPresent, minutesPerMatch: $minutesPerMatch, flagMinutes: $flagMinutes, flagShifts: $flagShifts, titles: $titles, trainingPoints: $trainingPoints, recentForm: $recentForm)';
}


}

/// @nodoc
abstract mixin class _$StatsRowCopyWith<$Res> implements $StatsRowCopyWith<$Res> {
  factory _$StatsRowCopyWith(_StatsRow value, $Res Function(_StatsRow) _then) = __$StatsRowCopyWithImpl;
@override @useResult
$Res call({
@asInt int playerId, String name,@asIntOrNull int? shirtNumber, String? position, String? avatarUrl,@asDouble double attendanceRate,@asDouble double attendanceMatchRate,@asDouble double attendanceTrainingRate,@asInt int minutes,@asInt int goals,@asInt int assists,@asInt int yellow,@asInt int red,@asInt int matchesPlayed,@asInt int matchesPresent,@asInt int minutesPerMatch,@asInt int flagMinutes,@asInt int flagShifts, List<StatsTitle> titles,@asInt int trainingPoints, List<StatsFormEntry> recentForm
});




}
/// @nodoc
class __$StatsRowCopyWithImpl<$Res>
    implements _$StatsRowCopyWith<$Res> {
  __$StatsRowCopyWithImpl(this._self, this._then);

  final _StatsRow _self;
  final $Res Function(_StatsRow) _then;

/// Create a copy of StatsRow
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? playerId = null,Object? name = null,Object? shirtNumber = freezed,Object? position = freezed,Object? avatarUrl = freezed,Object? attendanceRate = null,Object? attendanceMatchRate = null,Object? attendanceTrainingRate = null,Object? minutes = null,Object? goals = null,Object? assists = null,Object? yellow = null,Object? red = null,Object? matchesPlayed = null,Object? matchesPresent = null,Object? minutesPerMatch = null,Object? flagMinutes = null,Object? flagShifts = null,Object? titles = null,Object? trainingPoints = null,Object? recentForm = null,}) {
  return _then(_StatsRow(
playerId: null == playerId ? _self.playerId : playerId // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,shirtNumber: freezed == shirtNumber ? _self.shirtNumber : shirtNumber // ignore: cast_nullable_to_non_nullable
as int?,position: freezed == position ? _self.position : position // ignore: cast_nullable_to_non_nullable
as String?,avatarUrl: freezed == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String?,attendanceRate: null == attendanceRate ? _self.attendanceRate : attendanceRate // ignore: cast_nullable_to_non_nullable
as double,attendanceMatchRate: null == attendanceMatchRate ? _self.attendanceMatchRate : attendanceMatchRate // ignore: cast_nullable_to_non_nullable
as double,attendanceTrainingRate: null == attendanceTrainingRate ? _self.attendanceTrainingRate : attendanceTrainingRate // ignore: cast_nullable_to_non_nullable
as double,minutes: null == minutes ? _self.minutes : minutes // ignore: cast_nullable_to_non_nullable
as int,goals: null == goals ? _self.goals : goals // ignore: cast_nullable_to_non_nullable
as int,assists: null == assists ? _self.assists : assists // ignore: cast_nullable_to_non_nullable
as int,yellow: null == yellow ? _self.yellow : yellow // ignore: cast_nullable_to_non_nullable
as int,red: null == red ? _self.red : red // ignore: cast_nullable_to_non_nullable
as int,matchesPlayed: null == matchesPlayed ? _self.matchesPlayed : matchesPlayed // ignore: cast_nullable_to_non_nullable
as int,matchesPresent: null == matchesPresent ? _self.matchesPresent : matchesPresent // ignore: cast_nullable_to_non_nullable
as int,minutesPerMatch: null == minutesPerMatch ? _self.minutesPerMatch : minutesPerMatch // ignore: cast_nullable_to_non_nullable
as int,flagMinutes: null == flagMinutes ? _self.flagMinutes : flagMinutes // ignore: cast_nullable_to_non_nullable
as int,flagShifts: null == flagShifts ? _self.flagShifts : flagShifts // ignore: cast_nullable_to_non_nullable
as int,titles: null == titles ? _self._titles : titles // ignore: cast_nullable_to_non_nullable
as List<StatsTitle>,trainingPoints: null == trainingPoints ? _self.trainingPoints : trainingPoints // ignore: cast_nullable_to_non_nullable
as int,recentForm: null == recentForm ? _self._recentForm : recentForm // ignore: cast_nullable_to_non_nullable
as List<StatsFormEntry>,
  ));
}


}


/// @nodoc
mixin _$StatsFormEntry {

@asIntOrNull int? get eventId;/// `match` of `training`.
 String get type;/// `present`, `absent`, `nonplay` of `pending`.
 String get status;
/// Create a copy of StatsFormEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StatsFormEntryCopyWith<StatsFormEntry> get copyWith => _$StatsFormEntryCopyWithImpl<StatsFormEntry>(this as StatsFormEntry, _$identity);

  /// Serializes this StatsFormEntry to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StatsFormEntry&&(identical(other.eventId, eventId) || other.eventId == eventId)&&(identical(other.type, type) || other.type == type)&&(identical(other.status, status) || other.status == status));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,eventId,type,status);

@override
String toString() {
  return 'StatsFormEntry(eventId: $eventId, type: $type, status: $status)';
}


}

/// @nodoc
abstract mixin class $StatsFormEntryCopyWith<$Res>  {
  factory $StatsFormEntryCopyWith(StatsFormEntry value, $Res Function(StatsFormEntry) _then) = _$StatsFormEntryCopyWithImpl;
@useResult
$Res call({
@asIntOrNull int? eventId, String type, String status
});




}
/// @nodoc
class _$StatsFormEntryCopyWithImpl<$Res>
    implements $StatsFormEntryCopyWith<$Res> {
  _$StatsFormEntryCopyWithImpl(this._self, this._then);

  final StatsFormEntry _self;
  final $Res Function(StatsFormEntry) _then;

/// Create a copy of StatsFormEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? eventId = freezed,Object? type = null,Object? status = null,}) {
  return _then(_self.copyWith(
eventId: freezed == eventId ? _self.eventId : eventId // ignore: cast_nullable_to_non_nullable
as int?,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [StatsFormEntry].
extension StatsFormEntryPatterns on StatsFormEntry {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StatsFormEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StatsFormEntry() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StatsFormEntry value)  $default,){
final _that = this;
switch (_that) {
case _StatsFormEntry():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StatsFormEntry value)?  $default,){
final _that = this;
switch (_that) {
case _StatsFormEntry() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@asIntOrNull  int? eventId,  String type,  String status)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StatsFormEntry() when $default != null:
return $default(_that.eventId,_that.type,_that.status);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@asIntOrNull  int? eventId,  String type,  String status)  $default,) {final _that = this;
switch (_that) {
case _StatsFormEntry():
return $default(_that.eventId,_that.type,_that.status);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@asIntOrNull  int? eventId,  String type,  String status)?  $default,) {final _that = this;
switch (_that) {
case _StatsFormEntry() when $default != null:
return $default(_that.eventId,_that.type,_that.status);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StatsFormEntry implements StatsFormEntry {
  const _StatsFormEntry({@asIntOrNull this.eventId, this.type = '', this.status = 'pending'});
  factory _StatsFormEntry.fromJson(Map<String, dynamic> json) => _$StatsFormEntryFromJson(json);

@override@asIntOrNull final  int? eventId;
/// `match` of `training`.
@override@JsonKey() final  String type;
/// `present`, `absent`, `nonplay` of `pending`.
@override@JsonKey() final  String status;

/// Create a copy of StatsFormEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StatsFormEntryCopyWith<_StatsFormEntry> get copyWith => __$StatsFormEntryCopyWithImpl<_StatsFormEntry>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StatsFormEntryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StatsFormEntry&&(identical(other.eventId, eventId) || other.eventId == eventId)&&(identical(other.type, type) || other.type == type)&&(identical(other.status, status) || other.status == status));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,eventId,type,status);

@override
String toString() {
  return 'StatsFormEntry(eventId: $eventId, type: $type, status: $status)';
}


}

/// @nodoc
abstract mixin class _$StatsFormEntryCopyWith<$Res> implements $StatsFormEntryCopyWith<$Res> {
  factory _$StatsFormEntryCopyWith(_StatsFormEntry value, $Res Function(_StatsFormEntry) _then) = __$StatsFormEntryCopyWithImpl;
@override @useResult
$Res call({
@asIntOrNull int? eventId, String type, String status
});




}
/// @nodoc
class __$StatsFormEntryCopyWithImpl<$Res>
    implements _$StatsFormEntryCopyWith<$Res> {
  __$StatsFormEntryCopyWithImpl(this._self, this._then);

  final _StatsFormEntry _self;
  final $Res Function(_StatsFormEntry) _then;

/// Create a copy of StatsFormEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? eventId = freezed,Object? type = null,Object? status = null,}) {
  return _then(_StatsFormEntry(
eventId: freezed == eventId ? _self.eventId : eventId // ignore: cast_nullable_to_non_nullable
as int?,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$StatsPeriod {

 int get id; String get name; bool get isClosed;
/// Create a copy of StatsPeriod
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StatsPeriodCopyWith<StatsPeriod> get copyWith => _$StatsPeriodCopyWithImpl<StatsPeriod>(this as StatsPeriod, _$identity);

  /// Serializes this StatsPeriod to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StatsPeriod&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.isClosed, isClosed) || other.isClosed == isClosed));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,isClosed);

@override
String toString() {
  return 'StatsPeriod(id: $id, name: $name, isClosed: $isClosed)';
}


}

/// @nodoc
abstract mixin class $StatsPeriodCopyWith<$Res>  {
  factory $StatsPeriodCopyWith(StatsPeriod value, $Res Function(StatsPeriod) _then) = _$StatsPeriodCopyWithImpl;
@useResult
$Res call({
 int id, String name, bool isClosed
});




}
/// @nodoc
class _$StatsPeriodCopyWithImpl<$Res>
    implements $StatsPeriodCopyWith<$Res> {
  _$StatsPeriodCopyWithImpl(this._self, this._then);

  final StatsPeriod _self;
  final $Res Function(StatsPeriod) _then;

/// Create a copy of StatsPeriod
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? isClosed = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,isClosed: null == isClosed ? _self.isClosed : isClosed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [StatsPeriod].
extension StatsPeriodPatterns on StatsPeriod {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StatsPeriod value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StatsPeriod() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StatsPeriod value)  $default,){
final _that = this;
switch (_that) {
case _StatsPeriod():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StatsPeriod value)?  $default,){
final _that = this;
switch (_that) {
case _StatsPeriod() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  String name,  bool isClosed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StatsPeriod() when $default != null:
return $default(_that.id,_that.name,_that.isClosed);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  String name,  bool isClosed)  $default,) {final _that = this;
switch (_that) {
case _StatsPeriod():
return $default(_that.id,_that.name,_that.isClosed);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  String name,  bool isClosed)?  $default,) {final _that = this;
switch (_that) {
case _StatsPeriod() when $default != null:
return $default(_that.id,_that.name,_that.isClosed);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StatsPeriod implements StatsPeriod {
  const _StatsPeriod({required this.id, this.name = '', this.isClosed = false});
  factory _StatsPeriod.fromJson(Map<String, dynamic> json) => _$StatsPeriodFromJson(json);

@override final  int id;
@override@JsonKey() final  String name;
@override@JsonKey() final  bool isClosed;

/// Create a copy of StatsPeriod
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StatsPeriodCopyWith<_StatsPeriod> get copyWith => __$StatsPeriodCopyWithImpl<_StatsPeriod>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StatsPeriodToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StatsPeriod&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.isClosed, isClosed) || other.isClosed == isClosed));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,isClosed);

@override
String toString() {
  return 'StatsPeriod(id: $id, name: $name, isClosed: $isClosed)';
}


}

/// @nodoc
abstract mixin class _$StatsPeriodCopyWith<$Res> implements $StatsPeriodCopyWith<$Res> {
  factory _$StatsPeriodCopyWith(_StatsPeriod value, $Res Function(_StatsPeriod) _then) = __$StatsPeriodCopyWithImpl;
@override @useResult
$Res call({
 int id, String name, bool isClosed
});




}
/// @nodoc
class __$StatsPeriodCopyWithImpl<$Res>
    implements _$StatsPeriodCopyWith<$Res> {
  __$StatsPeriodCopyWithImpl(this._self, this._then);

  final _StatsPeriod _self;
  final $Res Function(_StatsPeriod) _then;

/// Create a copy of StatsPeriod
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? isClosed = null,}) {
  return _then(_StatsPeriod(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,isClosed: null == isClosed ? _self.isClosed : isClosed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$StatsHalf {

 String get key;@asStringOrNull String? get startsOn;@asStringOrNull String? get endsOn; bool get started;
/// Create a copy of StatsHalf
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StatsHalfCopyWith<StatsHalf> get copyWith => _$StatsHalfCopyWithImpl<StatsHalf>(this as StatsHalf, _$identity);

  /// Serializes this StatsHalf to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StatsHalf&&(identical(other.key, key) || other.key == key)&&(identical(other.startsOn, startsOn) || other.startsOn == startsOn)&&(identical(other.endsOn, endsOn) || other.endsOn == endsOn)&&(identical(other.started, started) || other.started == started));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,key,startsOn,endsOn,started);

@override
String toString() {
  return 'StatsHalf(key: $key, startsOn: $startsOn, endsOn: $endsOn, started: $started)';
}


}

/// @nodoc
abstract mixin class $StatsHalfCopyWith<$Res>  {
  factory $StatsHalfCopyWith(StatsHalf value, $Res Function(StatsHalf) _then) = _$StatsHalfCopyWithImpl;
@useResult
$Res call({
 String key,@asStringOrNull String? startsOn,@asStringOrNull String? endsOn, bool started
});




}
/// @nodoc
class _$StatsHalfCopyWithImpl<$Res>
    implements $StatsHalfCopyWith<$Res> {
  _$StatsHalfCopyWithImpl(this._self, this._then);

  final StatsHalf _self;
  final $Res Function(StatsHalf) _then;

/// Create a copy of StatsHalf
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? key = null,Object? startsOn = freezed,Object? endsOn = freezed,Object? started = null,}) {
  return _then(_self.copyWith(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,startsOn: freezed == startsOn ? _self.startsOn : startsOn // ignore: cast_nullable_to_non_nullable
as String?,endsOn: freezed == endsOn ? _self.endsOn : endsOn // ignore: cast_nullable_to_non_nullable
as String?,started: null == started ? _self.started : started // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [StatsHalf].
extension StatsHalfPatterns on StatsHalf {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StatsHalf value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StatsHalf() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StatsHalf value)  $default,){
final _that = this;
switch (_that) {
case _StatsHalf():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StatsHalf value)?  $default,){
final _that = this;
switch (_that) {
case _StatsHalf() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String key, @asStringOrNull  String? startsOn, @asStringOrNull  String? endsOn,  bool started)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StatsHalf() when $default != null:
return $default(_that.key,_that.startsOn,_that.endsOn,_that.started);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String key, @asStringOrNull  String? startsOn, @asStringOrNull  String? endsOn,  bool started)  $default,) {final _that = this;
switch (_that) {
case _StatsHalf():
return $default(_that.key,_that.startsOn,_that.endsOn,_that.started);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String key, @asStringOrNull  String? startsOn, @asStringOrNull  String? endsOn,  bool started)?  $default,) {final _that = this;
switch (_that) {
case _StatsHalf() when $default != null:
return $default(_that.key,_that.startsOn,_that.endsOn,_that.started);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StatsHalf implements StatsHalf {
  const _StatsHalf({required this.key, @asStringOrNull this.startsOn, @asStringOrNull this.endsOn, this.started = true});
  factory _StatsHalf.fromJson(Map<String, dynamic> json) => _$StatsHalfFromJson(json);

@override final  String key;
@override@asStringOrNull final  String? startsOn;
@override@asStringOrNull final  String? endsOn;
@override@JsonKey() final  bool started;

/// Create a copy of StatsHalf
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StatsHalfCopyWith<_StatsHalf> get copyWith => __$StatsHalfCopyWithImpl<_StatsHalf>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StatsHalfToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StatsHalf&&(identical(other.key, key) || other.key == key)&&(identical(other.startsOn, startsOn) || other.startsOn == startsOn)&&(identical(other.endsOn, endsOn) || other.endsOn == endsOn)&&(identical(other.started, started) || other.started == started));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,key,startsOn,endsOn,started);

@override
String toString() {
  return 'StatsHalf(key: $key, startsOn: $startsOn, endsOn: $endsOn, started: $started)';
}


}

/// @nodoc
abstract mixin class _$StatsHalfCopyWith<$Res> implements $StatsHalfCopyWith<$Res> {
  factory _$StatsHalfCopyWith(_StatsHalf value, $Res Function(_StatsHalf) _then) = __$StatsHalfCopyWithImpl;
@override @useResult
$Res call({
 String key,@asStringOrNull String? startsOn,@asStringOrNull String? endsOn, bool started
});




}
/// @nodoc
class __$StatsHalfCopyWithImpl<$Res>
    implements _$StatsHalfCopyWith<$Res> {
  __$StatsHalfCopyWithImpl(this._self, this._then);

  final _StatsHalf _self;
  final $Res Function(_StatsHalf) _then;

/// Create a copy of StatsHalf
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? key = null,Object? startsOn = freezed,Object? endsOn = freezed,Object? started = null,}) {
  return _then(_StatsHalf(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,startsOn: freezed == startsOn ? _self.startsOn : startsOn // ignore: cast_nullable_to_non_nullable
as String?,endsOn: freezed == endsOn ? _self.endsOn : endsOn // ignore: cast_nullable_to_non_nullable
as String?,started: null == started ? _self.started : started // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$TeamStats {

/// `season`, `5`, `10`, `half1` of `half2` (wat de server werkelijk
/// gebruikte).
@asStringOrNull String? get window;/// De badge-periodes (leeg als het team ze uit heeft) en de gekozen.
 List<StatsPeriod> get periods;@asIntOrNull int? get periodId;/// Vóór en na de winterstop; leeg bij een oudere server.
 List<StatsHalf> get halves;@asIntOrNull int? get seasonId; List<SeasonOption> get seasons;@asIntOrNull int? get myPlayerId; List<StatsRow> get rows;
/// Create a copy of TeamStats
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TeamStatsCopyWith<TeamStats> get copyWith => _$TeamStatsCopyWithImpl<TeamStats>(this as TeamStats, _$identity);

  /// Serializes this TeamStats to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TeamStats&&(identical(other.window, window) || other.window == window)&&const DeepCollectionEquality().equals(other.periods, periods)&&(identical(other.periodId, periodId) || other.periodId == periodId)&&const DeepCollectionEquality().equals(other.halves, halves)&&(identical(other.seasonId, seasonId) || other.seasonId == seasonId)&&const DeepCollectionEquality().equals(other.seasons, seasons)&&(identical(other.myPlayerId, myPlayerId) || other.myPlayerId == myPlayerId)&&const DeepCollectionEquality().equals(other.rows, rows));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,window,const DeepCollectionEquality().hash(periods),periodId,const DeepCollectionEquality().hash(halves),seasonId,const DeepCollectionEquality().hash(seasons),myPlayerId,const DeepCollectionEquality().hash(rows));

@override
String toString() {
  return 'TeamStats(window: $window, periods: $periods, periodId: $periodId, halves: $halves, seasonId: $seasonId, seasons: $seasons, myPlayerId: $myPlayerId, rows: $rows)';
}


}

/// @nodoc
abstract mixin class $TeamStatsCopyWith<$Res>  {
  factory $TeamStatsCopyWith(TeamStats value, $Res Function(TeamStats) _then) = _$TeamStatsCopyWithImpl;
@useResult
$Res call({
@asStringOrNull String? window, List<StatsPeriod> periods,@asIntOrNull int? periodId, List<StatsHalf> halves,@asIntOrNull int? seasonId, List<SeasonOption> seasons,@asIntOrNull int? myPlayerId, List<StatsRow> rows
});




}
/// @nodoc
class _$TeamStatsCopyWithImpl<$Res>
    implements $TeamStatsCopyWith<$Res> {
  _$TeamStatsCopyWithImpl(this._self, this._then);

  final TeamStats _self;
  final $Res Function(TeamStats) _then;

/// Create a copy of TeamStats
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? window = freezed,Object? periods = null,Object? periodId = freezed,Object? halves = null,Object? seasonId = freezed,Object? seasons = null,Object? myPlayerId = freezed,Object? rows = null,}) {
  return _then(_self.copyWith(
window: freezed == window ? _self.window : window // ignore: cast_nullable_to_non_nullable
as String?,periods: null == periods ? _self.periods : periods // ignore: cast_nullable_to_non_nullable
as List<StatsPeriod>,periodId: freezed == periodId ? _self.periodId : periodId // ignore: cast_nullable_to_non_nullable
as int?,halves: null == halves ? _self.halves : halves // ignore: cast_nullable_to_non_nullable
as List<StatsHalf>,seasonId: freezed == seasonId ? _self.seasonId : seasonId // ignore: cast_nullable_to_non_nullable
as int?,seasons: null == seasons ? _self.seasons : seasons // ignore: cast_nullable_to_non_nullable
as List<SeasonOption>,myPlayerId: freezed == myPlayerId ? _self.myPlayerId : myPlayerId // ignore: cast_nullable_to_non_nullable
as int?,rows: null == rows ? _self.rows : rows // ignore: cast_nullable_to_non_nullable
as List<StatsRow>,
  ));
}

}


/// Adds pattern-matching-related methods to [TeamStats].
extension TeamStatsPatterns on TeamStats {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TeamStats value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TeamStats() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TeamStats value)  $default,){
final _that = this;
switch (_that) {
case _TeamStats():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TeamStats value)?  $default,){
final _that = this;
switch (_that) {
case _TeamStats() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@asStringOrNull  String? window,  List<StatsPeriod> periods, @asIntOrNull  int? periodId,  List<StatsHalf> halves, @asIntOrNull  int? seasonId,  List<SeasonOption> seasons, @asIntOrNull  int? myPlayerId,  List<StatsRow> rows)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TeamStats() when $default != null:
return $default(_that.window,_that.periods,_that.periodId,_that.halves,_that.seasonId,_that.seasons,_that.myPlayerId,_that.rows);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@asStringOrNull  String? window,  List<StatsPeriod> periods, @asIntOrNull  int? periodId,  List<StatsHalf> halves, @asIntOrNull  int? seasonId,  List<SeasonOption> seasons, @asIntOrNull  int? myPlayerId,  List<StatsRow> rows)  $default,) {final _that = this;
switch (_that) {
case _TeamStats():
return $default(_that.window,_that.periods,_that.periodId,_that.halves,_that.seasonId,_that.seasons,_that.myPlayerId,_that.rows);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@asStringOrNull  String? window,  List<StatsPeriod> periods, @asIntOrNull  int? periodId,  List<StatsHalf> halves, @asIntOrNull  int? seasonId,  List<SeasonOption> seasons, @asIntOrNull  int? myPlayerId,  List<StatsRow> rows)?  $default,) {final _that = this;
switch (_that) {
case _TeamStats() when $default != null:
return $default(_that.window,_that.periods,_that.periodId,_that.halves,_that.seasonId,_that.seasons,_that.myPlayerId,_that.rows);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TeamStats extends TeamStats {
  const _TeamStats({@asStringOrNull this.window, final  List<StatsPeriod> periods = const <StatsPeriod>[], @asIntOrNull this.periodId, final  List<StatsHalf> halves = const <StatsHalf>[], @asIntOrNull this.seasonId, final  List<SeasonOption> seasons = const <SeasonOption>[], @asIntOrNull this.myPlayerId, final  List<StatsRow> rows = const <StatsRow>[]}): _periods = periods,_halves = halves,_seasons = seasons,_rows = rows,super._();
  factory _TeamStats.fromJson(Map<String, dynamic> json) => _$TeamStatsFromJson(json);

/// `season`, `5`, `10`, `half1` of `half2` (wat de server werkelijk
/// gebruikte).
@override@asStringOrNull final  String? window;
/// De badge-periodes (leeg als het team ze uit heeft) en de gekozen.
 final  List<StatsPeriod> _periods;
/// De badge-periodes (leeg als het team ze uit heeft) en de gekozen.
@override@JsonKey() List<StatsPeriod> get periods {
  if (_periods is EqualUnmodifiableListView) return _periods;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_periods);
}

@override@asIntOrNull final  int? periodId;
/// Vóór en na de winterstop; leeg bij een oudere server.
 final  List<StatsHalf> _halves;
/// Vóór en na de winterstop; leeg bij een oudere server.
@override@JsonKey() List<StatsHalf> get halves {
  if (_halves is EqualUnmodifiableListView) return _halves;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_halves);
}

@override@asIntOrNull final  int? seasonId;
 final  List<SeasonOption> _seasons;
@override@JsonKey() List<SeasonOption> get seasons {
  if (_seasons is EqualUnmodifiableListView) return _seasons;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_seasons);
}

@override@asIntOrNull final  int? myPlayerId;
 final  List<StatsRow> _rows;
@override@JsonKey() List<StatsRow> get rows {
  if (_rows is EqualUnmodifiableListView) return _rows;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_rows);
}


/// Create a copy of TeamStats
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TeamStatsCopyWith<_TeamStats> get copyWith => __$TeamStatsCopyWithImpl<_TeamStats>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TeamStatsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _TeamStats&&(identical(other.window, window) || other.window == window)&&const DeepCollectionEquality().equals(other._periods, _periods)&&(identical(other.periodId, periodId) || other.periodId == periodId)&&const DeepCollectionEquality().equals(other._halves, _halves)&&(identical(other.seasonId, seasonId) || other.seasonId == seasonId)&&const DeepCollectionEquality().equals(other._seasons, _seasons)&&(identical(other.myPlayerId, myPlayerId) || other.myPlayerId == myPlayerId)&&const DeepCollectionEquality().equals(other._rows, _rows));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,window,const DeepCollectionEquality().hash(_periods),periodId,const DeepCollectionEquality().hash(_halves),seasonId,const DeepCollectionEquality().hash(_seasons),myPlayerId,const DeepCollectionEquality().hash(_rows));

@override
String toString() {
  return 'TeamStats(window: $window, periods: $periods, periodId: $periodId, halves: $halves, seasonId: $seasonId, seasons: $seasons, myPlayerId: $myPlayerId, rows: $rows)';
}


}

/// @nodoc
abstract mixin class _$TeamStatsCopyWith<$Res> implements $TeamStatsCopyWith<$Res> {
  factory _$TeamStatsCopyWith(_TeamStats value, $Res Function(_TeamStats) _then) = __$TeamStatsCopyWithImpl;
@override @useResult
$Res call({
@asStringOrNull String? window, List<StatsPeriod> periods,@asIntOrNull int? periodId, List<StatsHalf> halves,@asIntOrNull int? seasonId, List<SeasonOption> seasons,@asIntOrNull int? myPlayerId, List<StatsRow> rows
});




}
/// @nodoc
class __$TeamStatsCopyWithImpl<$Res>
    implements _$TeamStatsCopyWith<$Res> {
  __$TeamStatsCopyWithImpl(this._self, this._then);

  final _TeamStats _self;
  final $Res Function(_TeamStats) _then;

/// Create a copy of TeamStats
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? window = freezed,Object? periods = null,Object? periodId = freezed,Object? halves = null,Object? seasonId = freezed,Object? seasons = null,Object? myPlayerId = freezed,Object? rows = null,}) {
  return _then(_TeamStats(
window: freezed == window ? _self.window : window // ignore: cast_nullable_to_non_nullable
as String?,periods: null == periods ? _self._periods : periods // ignore: cast_nullable_to_non_nullable
as List<StatsPeriod>,periodId: freezed == periodId ? _self.periodId : periodId // ignore: cast_nullable_to_non_nullable
as int?,halves: null == halves ? _self._halves : halves // ignore: cast_nullable_to_non_nullable
as List<StatsHalf>,seasonId: freezed == seasonId ? _self.seasonId : seasonId // ignore: cast_nullable_to_non_nullable
as int?,seasons: null == seasons ? _self._seasons : seasons // ignore: cast_nullable_to_non_nullable
as List<SeasonOption>,myPlayerId: freezed == myPlayerId ? _self.myPlayerId : myPlayerId // ignore: cast_nullable_to_non_nullable
as int?,rows: null == rows ? _self._rows : rows // ignore: cast_nullable_to_non_nullable
as List<StatsRow>,
  ));
}


}

// dart format on
