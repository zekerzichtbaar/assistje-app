// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'team_membership.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_TeamMembership _$TeamMembershipFromJson(
  Map<String, dynamic> json,
) => _TeamMembership(
  team: Team.fromJson(json['team'] as Map<String, dynamic>),
  role:
      $enumDecodeNullable(
        _$TeamRoleEnumMap,
        json['role'],
        unknownValue: TeamRole.unknown,
      ) ??
      TeamRole.player,
  playerName: json['player_name'] as String?,
  abilities:
      (json['abilities'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  features:
      (json['features'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, e as bool),
      ) ??
      const <String, bool>{},
  sport: json['sport'] as Map<String, dynamic>? ?? const <String, dynamic>{},
  hasPoule: json['has_poule'] as bool? ?? false,
  hasDuties: json['has_duties'] as bool? ?? false,
  onboardingOpen: json['onboarding_open'] as bool? ?? false,
  onlyTrainer: json['only_trainer'] as bool? ?? false,
  unreadNotificationsCount:
      (json['unread_notifications_count'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$TeamMembershipToJson(_TeamMembership instance) =>
    <String, dynamic>{
      'team': instance.team.toJson(),
      'role': _$TeamRoleEnumMap[instance.role]!,
      'player_name': instance.playerName,
      'abilities': instance.abilities,
      'features': instance.features,
      'sport': instance.sport,
      'has_poule': instance.hasPoule,
      'has_duties': instance.hasDuties,
      'onboarding_open': instance.onboardingOpen,
      'only_trainer': instance.onlyTrainer,
      'unread_notifications_count': instance.unreadNotificationsCount,
    };

const _$TeamRoleEnumMap = {
  TeamRole.trainer: 'trainer',
  TeamRole.player: 'player',
  TeamRole.spectator: 'spectator',
  TeamRole.unknown: 'unknown',
};
