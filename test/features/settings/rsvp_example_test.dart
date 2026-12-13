import 'package:assistje/features/settings/data/models/settings_models.dart';
import 'package:assistje/features/settings/data/rsvp_example.dart';
import 'package:flutter_test/flutter_test.dart';

// Dezelfde gevallen als RsvpDeadlineModesTest in vogels3: het voorbeeld in de
// app moet kloppen met wat de server doet.
void main() {
  const saturday = (weekday: 6, time: '14:30');
  const tuesday = (weekday: 2, time: '19:00');

  String? at(RsvpRule rule, WeekMoment start) {
    final e = exampleRsvpDeadline(rule, start);
    return e == null ? null : '${e.at.weekday} ${e.at.time} -${e.daysBefore}';
  }

  test('dagen vooraf op een vast tijdstip', () {
    const two = RsvpRule(mode: RsvpMode.days, days: 2, time: '18:00');
    const zero = RsvpRule(mode: RsvpMode.days, days: 0, time: '16:00');
    expect(at(two, saturday), '4 18:00 -2');
    expect(at(zero, tuesday), '2 16:00 -0');
    expect(at(zero, (weekday: 6, time: '10:00')), '6 10:00 -0');
  });

  test('uren vooraf, ook over de weekgrens', () {
    expect(at(const RsvpRule(hours: 4), tuesday), '2 15:00 -0');
    expect(at(const RsvpRule(hours: 72), tuesday), '6 19:00 -3');
  });

  test('wekelijks: het laatste moment vóór de aanvang', () {
    const thursday = RsvpRule(mode: RsvpMode.weekly, weekday: 4, time: '20:00');
    const atStart = RsvpRule(mode: RsvpMode.weekly, weekday: 2, time: '19:00');
    expect(at(thursday, saturday), '4 20:00 -2');
    expect(at(atStart, tuesday), '2 19:00 -7');
  });

  test('nog niet compleet geeft geen voorbeeld', () {
    expect(at(const RsvpRule(), tuesday), isNull);
    expect(at(const RsvpRule(mode: RsvpMode.days, days: 1), tuesday), isNull);
  });
}
