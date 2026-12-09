// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'me.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Me _$MeFromJson(Map<String, dynamic> json) => _Me(
  user: User.fromJson(json['user'] as Map<String, dynamic>),
  teams:
      (json['teams'] as List<dynamic>?)
          ?.map((e) => TeamMembership.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <TeamMembership>[],
  terms: json['terms'] == null
      ? null
      : TermsStatus.fromJson(json['terms'] as Map<String, dynamic>),
);

Map<String, dynamic> _$MeToJson(_Me instance) => <String, dynamic>{
  'user': instance.user.toJson(),
  'teams': instance.teams.map((e) => e.toJson()).toList(),
  'terms': instance.terms?.toJson(),
};

_TermsStatus _$TermsStatusFromJson(Map<String, dynamic> json) => _TermsStatus(
  version: json['version'] as String,
  accepted: json['accepted'] as bool? ?? true,
  termsUrl: json['terms_url'] as String?,
  privacyUrl: json['privacy_url'] as String?,
);

Map<String, dynamic> _$TermsStatusToJson(_TermsStatus instance) =>
    <String, dynamic>{
      'version': instance.version,
      'accepted': instance.accepted,
      'terms_url': instance.termsUrl,
      'privacy_url': instance.privacyUrl,
    };
