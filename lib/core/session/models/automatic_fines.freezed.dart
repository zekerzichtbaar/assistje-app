// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'automatic_fines.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$AutomaticFines {

 bool get missedRsvpTraining; bool get missedRsvpMatch;
/// Create a copy of AutomaticFines
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AutomaticFinesCopyWith<AutomaticFines> get copyWith => _$AutomaticFinesCopyWithImpl<AutomaticFines>(this as AutomaticFines, _$identity);

  /// Serializes this AutomaticFines to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AutomaticFines&&(identical(other.missedRsvpTraining, missedRsvpTraining) || other.missedRsvpTraining == missedRsvpTraining)&&(identical(other.missedRsvpMatch, missedRsvpMatch) || other.missedRsvpMatch == missedRsvpMatch));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,missedRsvpTraining,missedRsvpMatch);

@override
String toString() {
  return 'AutomaticFines(missedRsvpTraining: $missedRsvpTraining, missedRsvpMatch: $missedRsvpMatch)';
}


}

/// @nodoc
abstract mixin class $AutomaticFinesCopyWith<$Res>  {
  factory $AutomaticFinesCopyWith(AutomaticFines value, $Res Function(AutomaticFines) _then) = _$AutomaticFinesCopyWithImpl;
@useResult
$Res call({
 bool missedRsvpTraining, bool missedRsvpMatch
});




}
/// @nodoc
class _$AutomaticFinesCopyWithImpl<$Res>
    implements $AutomaticFinesCopyWith<$Res> {
  _$AutomaticFinesCopyWithImpl(this._self, this._then);

  final AutomaticFines _self;
  final $Res Function(AutomaticFines) _then;

/// Create a copy of AutomaticFines
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? missedRsvpTraining = null,Object? missedRsvpMatch = null,}) {
  return _then(_self.copyWith(
missedRsvpTraining: null == missedRsvpTraining ? _self.missedRsvpTraining : missedRsvpTraining // ignore: cast_nullable_to_non_nullable
as bool,missedRsvpMatch: null == missedRsvpMatch ? _self.missedRsvpMatch : missedRsvpMatch // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [AutomaticFines].
extension AutomaticFinesPatterns on AutomaticFines {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AutomaticFines value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AutomaticFines() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AutomaticFines value)  $default,){
final _that = this;
switch (_that) {
case _AutomaticFines():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AutomaticFines value)?  $default,){
final _that = this;
switch (_that) {
case _AutomaticFines() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool missedRsvpTraining,  bool missedRsvpMatch)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AutomaticFines() when $default != null:
return $default(_that.missedRsvpTraining,_that.missedRsvpMatch);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool missedRsvpTraining,  bool missedRsvpMatch)  $default,) {final _that = this;
switch (_that) {
case _AutomaticFines():
return $default(_that.missedRsvpTraining,_that.missedRsvpMatch);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool missedRsvpTraining,  bool missedRsvpMatch)?  $default,) {final _that = this;
switch (_that) {
case _AutomaticFines() when $default != null:
return $default(_that.missedRsvpTraining,_that.missedRsvpMatch);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AutomaticFines implements AutomaticFines {
  const _AutomaticFines({this.missedRsvpTraining = true, this.missedRsvpMatch = true});
  factory _AutomaticFines.fromJson(Map<String, dynamic> json) => _$AutomaticFinesFromJson(json);

@override@JsonKey() final  bool missedRsvpTraining;
@override@JsonKey() final  bool missedRsvpMatch;

/// Create a copy of AutomaticFines
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AutomaticFinesCopyWith<_AutomaticFines> get copyWith => __$AutomaticFinesCopyWithImpl<_AutomaticFines>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AutomaticFinesToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AutomaticFines&&(identical(other.missedRsvpTraining, missedRsvpTraining) || other.missedRsvpTraining == missedRsvpTraining)&&(identical(other.missedRsvpMatch, missedRsvpMatch) || other.missedRsvpMatch == missedRsvpMatch));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,missedRsvpTraining,missedRsvpMatch);

@override
String toString() {
  return 'AutomaticFines(missedRsvpTraining: $missedRsvpTraining, missedRsvpMatch: $missedRsvpMatch)';
}


}

/// @nodoc
abstract mixin class _$AutomaticFinesCopyWith<$Res> implements $AutomaticFinesCopyWith<$Res> {
  factory _$AutomaticFinesCopyWith(_AutomaticFines value, $Res Function(_AutomaticFines) _then) = __$AutomaticFinesCopyWithImpl;
@override @useResult
$Res call({
 bool missedRsvpTraining, bool missedRsvpMatch
});




}
/// @nodoc
class __$AutomaticFinesCopyWithImpl<$Res>
    implements _$AutomaticFinesCopyWith<$Res> {
  __$AutomaticFinesCopyWithImpl(this._self, this._then);

  final _AutomaticFines _self;
  final $Res Function(_AutomaticFines) _then;

/// Create a copy of AutomaticFines
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? missedRsvpTraining = null,Object? missedRsvpMatch = null,}) {
  return _then(_AutomaticFines(
missedRsvpTraining: null == missedRsvpTraining ? _self.missedRsvpTraining : missedRsvpTraining // ignore: cast_nullable_to_non_nullable
as bool,missedRsvpMatch: null == missedRsvpMatch ? _self.missedRsvpMatch : missedRsvpMatch // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
