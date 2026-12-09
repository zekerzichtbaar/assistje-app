// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'me.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Me {

 User get user; List<TeamMembership> get teams;/// Voorwaarden + privacyverklaring; `null` bij een server van vóór dit
/// veld (dan vraagt de app niets).
 TermsStatus? get terms;
/// Create a copy of Me
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MeCopyWith<Me> get copyWith => _$MeCopyWithImpl<Me>(this as Me, _$identity);

  /// Serializes this Me to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Me&&(identical(other.user, user) || other.user == user)&&const DeepCollectionEquality().equals(other.teams, teams)&&(identical(other.terms, terms) || other.terms == terms));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,user,const DeepCollectionEquality().hash(teams),terms);

@override
String toString() {
  return 'Me(user: $user, teams: $teams, terms: $terms)';
}


}

/// @nodoc
abstract mixin class $MeCopyWith<$Res>  {
  factory $MeCopyWith(Me value, $Res Function(Me) _then) = _$MeCopyWithImpl;
@useResult
$Res call({
 User user, List<TeamMembership> teams, TermsStatus? terms
});


$UserCopyWith<$Res> get user;$TermsStatusCopyWith<$Res>? get terms;

}
/// @nodoc
class _$MeCopyWithImpl<$Res>
    implements $MeCopyWith<$Res> {
  _$MeCopyWithImpl(this._self, this._then);

  final Me _self;
  final $Res Function(Me) _then;

/// Create a copy of Me
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? user = null,Object? teams = null,Object? terms = freezed,}) {
  return _then(_self.copyWith(
user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as User,teams: null == teams ? _self.teams : teams // ignore: cast_nullable_to_non_nullable
as List<TeamMembership>,terms: freezed == terms ? _self.terms : terms // ignore: cast_nullable_to_non_nullable
as TermsStatus?,
  ));
}
/// Create a copy of Me
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserCopyWith<$Res> get user {
  
  return $UserCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}/// Create a copy of Me
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TermsStatusCopyWith<$Res>? get terms {
    if (_self.terms == null) {
    return null;
  }

  return $TermsStatusCopyWith<$Res>(_self.terms!, (value) {
    return _then(_self.copyWith(terms: value));
  });
}
}


/// Adds pattern-matching-related methods to [Me].
extension MePatterns on Me {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Me value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Me() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Me value)  $default,){
final _that = this;
switch (_that) {
case _Me():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Me value)?  $default,){
final _that = this;
switch (_that) {
case _Me() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( User user,  List<TeamMembership> teams,  TermsStatus? terms)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Me() when $default != null:
return $default(_that.user,_that.teams,_that.terms);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( User user,  List<TeamMembership> teams,  TermsStatus? terms)  $default,) {final _that = this;
switch (_that) {
case _Me():
return $default(_that.user,_that.teams,_that.terms);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( User user,  List<TeamMembership> teams,  TermsStatus? terms)?  $default,) {final _that = this;
switch (_that) {
case _Me() when $default != null:
return $default(_that.user,_that.teams,_that.terms);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Me implements Me {
  const _Me({required this.user, final  List<TeamMembership> teams = const <TeamMembership>[], this.terms}): _teams = teams;
  factory _Me.fromJson(Map<String, dynamic> json) => _$MeFromJson(json);

@override final  User user;
 final  List<TeamMembership> _teams;
@override@JsonKey() List<TeamMembership> get teams {
  if (_teams is EqualUnmodifiableListView) return _teams;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_teams);
}

/// Voorwaarden + privacyverklaring; `null` bij een server van vóór dit
/// veld (dan vraagt de app niets).
@override final  TermsStatus? terms;

/// Create a copy of Me
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MeCopyWith<_Me> get copyWith => __$MeCopyWithImpl<_Me>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MeToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Me&&(identical(other.user, user) || other.user == user)&&const DeepCollectionEquality().equals(other._teams, _teams)&&(identical(other.terms, terms) || other.terms == terms));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,user,const DeepCollectionEquality().hash(_teams),terms);

@override
String toString() {
  return 'Me(user: $user, teams: $teams, terms: $terms)';
}


}

/// @nodoc
abstract mixin class _$MeCopyWith<$Res> implements $MeCopyWith<$Res> {
  factory _$MeCopyWith(_Me value, $Res Function(_Me) _then) = __$MeCopyWithImpl;
@override @useResult
$Res call({
 User user, List<TeamMembership> teams, TermsStatus? terms
});


@override $UserCopyWith<$Res> get user;@override $TermsStatusCopyWith<$Res>? get terms;

}
/// @nodoc
class __$MeCopyWithImpl<$Res>
    implements _$MeCopyWith<$Res> {
  __$MeCopyWithImpl(this._self, this._then);

  final _Me _self;
  final $Res Function(_Me) _then;

/// Create a copy of Me
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? user = null,Object? teams = null,Object? terms = freezed,}) {
  return _then(_Me(
user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as User,teams: null == teams ? _self._teams : teams // ignore: cast_nullable_to_non_nullable
as List<TeamMembership>,terms: freezed == terms ? _self.terms : terms // ignore: cast_nullable_to_non_nullable
as TermsStatus?,
  ));
}

/// Create a copy of Me
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserCopyWith<$Res> get user {
  
  return $UserCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}/// Create a copy of Me
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$TermsStatusCopyWith<$Res>? get terms {
    if (_self.terms == null) {
    return null;
  }

  return $TermsStatusCopyWith<$Res>(_self.terms!, (value) {
    return _then(_self.copyWith(terms: value));
  });
}
}


/// @nodoc
mixin _$TermsStatus {

 String get version; bool get accepted; String? get termsUrl; String? get privacyUrl;
/// Create a copy of TermsStatus
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TermsStatusCopyWith<TermsStatus> get copyWith => _$TermsStatusCopyWithImpl<TermsStatus>(this as TermsStatus, _$identity);

  /// Serializes this TermsStatus to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TermsStatus&&(identical(other.version, version) || other.version == version)&&(identical(other.accepted, accepted) || other.accepted == accepted)&&(identical(other.termsUrl, termsUrl) || other.termsUrl == termsUrl)&&(identical(other.privacyUrl, privacyUrl) || other.privacyUrl == privacyUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,version,accepted,termsUrl,privacyUrl);

@override
String toString() {
  return 'TermsStatus(version: $version, accepted: $accepted, termsUrl: $termsUrl, privacyUrl: $privacyUrl)';
}


}

/// @nodoc
abstract mixin class $TermsStatusCopyWith<$Res>  {
  factory $TermsStatusCopyWith(TermsStatus value, $Res Function(TermsStatus) _then) = _$TermsStatusCopyWithImpl;
@useResult
$Res call({
 String version, bool accepted, String? termsUrl, String? privacyUrl
});




}
/// @nodoc
class _$TermsStatusCopyWithImpl<$Res>
    implements $TermsStatusCopyWith<$Res> {
  _$TermsStatusCopyWithImpl(this._self, this._then);

  final TermsStatus _self;
  final $Res Function(TermsStatus) _then;

/// Create a copy of TermsStatus
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? version = null,Object? accepted = null,Object? termsUrl = freezed,Object? privacyUrl = freezed,}) {
  return _then(_self.copyWith(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,accepted: null == accepted ? _self.accepted : accepted // ignore: cast_nullable_to_non_nullable
as bool,termsUrl: freezed == termsUrl ? _self.termsUrl : termsUrl // ignore: cast_nullable_to_non_nullable
as String?,privacyUrl: freezed == privacyUrl ? _self.privacyUrl : privacyUrl // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [TermsStatus].
extension TermsStatusPatterns on TermsStatus {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TermsStatus value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TermsStatus() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TermsStatus value)  $default,){
final _that = this;
switch (_that) {
case _TermsStatus():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TermsStatus value)?  $default,){
final _that = this;
switch (_that) {
case _TermsStatus() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String version,  bool accepted,  String? termsUrl,  String? privacyUrl)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TermsStatus() when $default != null:
return $default(_that.version,_that.accepted,_that.termsUrl,_that.privacyUrl);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String version,  bool accepted,  String? termsUrl,  String? privacyUrl)  $default,) {final _that = this;
switch (_that) {
case _TermsStatus():
return $default(_that.version,_that.accepted,_that.termsUrl,_that.privacyUrl);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String version,  bool accepted,  String? termsUrl,  String? privacyUrl)?  $default,) {final _that = this;
switch (_that) {
case _TermsStatus() when $default != null:
return $default(_that.version,_that.accepted,_that.termsUrl,_that.privacyUrl);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TermsStatus implements TermsStatus {
  const _TermsStatus({required this.version, this.accepted = true, this.termsUrl, this.privacyUrl});
  factory _TermsStatus.fromJson(Map<String, dynamic> json) => _$TermsStatusFromJson(json);

@override final  String version;
@override@JsonKey() final  bool accepted;
@override final  String? termsUrl;
@override final  String? privacyUrl;

/// Create a copy of TermsStatus
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TermsStatusCopyWith<_TermsStatus> get copyWith => __$TermsStatusCopyWithImpl<_TermsStatus>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TermsStatusToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _TermsStatus&&(identical(other.version, version) || other.version == version)&&(identical(other.accepted, accepted) || other.accepted == accepted)&&(identical(other.termsUrl, termsUrl) || other.termsUrl == termsUrl)&&(identical(other.privacyUrl, privacyUrl) || other.privacyUrl == privacyUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,version,accepted,termsUrl,privacyUrl);

@override
String toString() {
  return 'TermsStatus(version: $version, accepted: $accepted, termsUrl: $termsUrl, privacyUrl: $privacyUrl)';
}


}

/// @nodoc
abstract mixin class _$TermsStatusCopyWith<$Res> implements $TermsStatusCopyWith<$Res> {
  factory _$TermsStatusCopyWith(_TermsStatus value, $Res Function(_TermsStatus) _then) = __$TermsStatusCopyWithImpl;
@override @useResult
$Res call({
 String version, bool accepted, String? termsUrl, String? privacyUrl
});




}
/// @nodoc
class __$TermsStatusCopyWithImpl<$Res>
    implements _$TermsStatusCopyWith<$Res> {
  __$TermsStatusCopyWithImpl(this._self, this._then);

  final _TermsStatus _self;
  final $Res Function(_TermsStatus) _then;

/// Create a copy of TermsStatus
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? version = null,Object? accepted = null,Object? termsUrl = freezed,Object? privacyUrl = freezed,}) {
  return _then(_TermsStatus(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String,accepted: null == accepted ? _self.accepted : accepted // ignore: cast_nullable_to_non_nullable
as bool,termsUrl: freezed == termsUrl ? _self.termsUrl : termsUrl // ignore: cast_nullable_to_non_nullable
as String?,privacyUrl: freezed == privacyUrl ? _self.privacyUrl : privacyUrl // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
