import 'dart:math' as math;

import 'models/settings_models.dart';

const int _day = 24 * 60;

int _minutes(String time) {
  final parts = time.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

/// Een dag en tijd in de week. [weekday] 1 = maandag … 7 = zondag.
typedef WeekMoment = ({int weekday, String time});

/// Rekent de deadline van [rule] voor bij een gangbare aanvang [start], met
/// dezelfde regels als de server (`App\Support\RsvpDeadline`). `null` als de
/// regel nog niet compleet is.
({WeekMoment at, int daysBefore})? exampleRsvpDeadline(
  RsvpRule rule,
  WeekMoment start,
) {
  final startDay = start.weekday - 1;
  final startAt = startDay * _day + _minutes(start.time);
  final int deadline;
  switch (rule) {
    case RsvpRule(mode: RsvpMode.relative, :final hours?):
      deadline = startAt - hours * 60;
    case RsvpRule(mode: RsvpMode.days, :final days?, :final time?):
      // Later dan de aanvang kan niet: dan is de aanvang de deadline.
      deadline = math.min((startDay - days) * _day + _minutes(time), startAt);
    case RsvpRule(mode: RsvpMode.weekly, :final weekday?, :final time?):
      final moment = (weekday - 1) * _day + _minutes(time);
      deadline = moment >= startAt ? moment - 7 * _day : moment;
    default:
      return null;
  }

  final day = (deadline / _day).floor();
  final minutes = deadline - day * _day;
  String two(int n) => n.toString().padLeft(2, '0');
  return (
    at: (
      weekday: day % 7 + 1,
      time: '${two(minutes ~/ 60)}:${two(minutes % 60)}',
    ),
    daysBefore: startDay - day,
  );
}
