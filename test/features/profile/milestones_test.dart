import 'package:assistje/features/profile/application/milestones.dart';
import 'package:assistje/features/profile/data/models/profile_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('alleen gehaalde drempels, en de eerste wedstrijd telt niet', () {
    final reached = reachedMilestones(
      const CareerStats(matchesPlayed: 52, goals: 1, motm: 4),
    ).map(milestoneId);
    expect(reached, ['goals:1', 'matches:10', 'matches:25', 'matches:50']);
  });

  test('de mooiste nieuwe: goals voor wedstrijden, dan de hoogste', () {
    final reached = reachedMilestones(
      const CareerStats(matchesPlayed: 50, goals: 10),
    );
    final seen = {'goals:1', 'matches:10', 'matches:25'};
    expect(milestoneId(nextMilestone(reached, seen)!), 'goals:10');
    expect(
      milestoneId(nextMilestone(reached, {...seen, 'goals:10'})!),
      'matches:50',
    );
    expect(nextMilestone(reached, reached.map(milestoneId).toSet()), isNull);
  });
}
