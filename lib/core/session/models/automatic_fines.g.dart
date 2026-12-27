// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'automatic_fines.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_AutomaticFines _$AutomaticFinesFromJson(Map<String, dynamic> json) =>
    _AutomaticFines(
      missedRsvpTraining: json['missed_rsvp_training'] as bool? ?? true,
      missedRsvpMatch: json['missed_rsvp_match'] as bool? ?? true,
    );

Map<String, dynamic> _$AutomaticFinesToJson(_AutomaticFines instance) =>
    <String, dynamic>{
      'missed_rsvp_training': instance.missedRsvpTraining,
      'missed_rsvp_match': instance.missedRsvpMatch,
    };
