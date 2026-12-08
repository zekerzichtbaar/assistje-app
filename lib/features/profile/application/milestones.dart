import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/theme_providers.dart';
import '../data/models/profile_models.dart';

/// Waar een mijlpaal over gaat.
enum MilestoneKind { goals, assists, motm, matches }

/// Een gehaalde mijlpaal: [threshold] keer [kind] (de 1e goal, de 50e
/// wedstrijd).
typedef Milestone = ({MilestoneKind kind, int threshold});

/// De drempels per soort. De eerste wedstrijd niet (dat heeft iedereen); de
/// eerste keer speler van de wedstrijd ook niet, die viert Daan al bij de
/// wedstrijd zelf.
const Map<MilestoneKind, List<int>> milestoneThresholds = {
  MilestoneKind.goals: [1, 10, 25, 50, 100, 150, 200],
  MilestoneKind.assists: [1, 10, 25, 50, 100],
  MilestoneKind.motm: [5, 10, 25, 50],
  MilestoneKind.matches: [10, 25, 50, 100, 150, 200, 250, 300, 400, 500],
};

int _count(CareerStats career, MilestoneKind kind) => switch (kind) {
  MilestoneKind.goals => career.goals,
  MilestoneKind.assists => career.assists,
  MilestoneKind.motm => career.motm,
  MilestoneKind.matches => career.matchesPlayed,
};

/// Alle mijlpalen die [career] heeft gehaald.
List<Milestone> reachedMilestones(CareerStats career) => [
  for (final MapEntry(key: kind, value: steps) in milestoneThresholds.entries)
    for (final threshold in steps)
      if (_count(career, kind) >= threshold) (kind: kind, threshold: threshold),
];

/// Welke mijlpaal Daan nu moet vieren, gegeven wat al [seen] is. Komen er
/// meer tegelijk binnen (een hattrick die de 10e goal en de 50e wedstrijd
/// is), dan de mooiste: de volgorde van [MilestoneKind], dan de hoogste.
Milestone? nextMilestone(List<Milestone> reached, Set<String> seen) {
  Milestone? best;
  for (final m in reached) {
    if (seen.contains(milestoneId(m))) continue;
    if (best == null ||
        m.kind.index < best.kind.index ||
        (m.kind == best.kind && m.threshold > best.threshold)) {
      best = m;
    }
  }
  return best;
}

String milestoneId(Milestone m) => '${m.kind.name}:${m.threshold}';

/// Welke mijlpalen al gevierd zijn, per gebruiker en team, op dit toestel.
///
/// De eerste keer (nog niets opgeslagen) telt alles wat al gehaald is als
/// gezien: wie de app installeert met 80 wedstrijden achter zijn naam krijgt
/// geen stapel oude feestjes, alleen wat er vanaf nu bij komt.
class MilestoneStore {
  MilestoneStore(this._prefs);

  final SharedPreferences _prefs;

  static String key(int userId, int teamId) =>
      'profile.milestones_seen.$userId.$teamId';

  /// `null` = nog nooit gekeken.
  Set<String>? seen(int userId, int teamId) =>
      _prefs.getStringList(key(userId, teamId))?.toSet();

  Future<void> markSeen(int userId, int teamId, Iterable<Milestone> ms) async {
    final all = {...?seen(userId, teamId), ...ms.map(milestoneId)};
    await _prefs.setStringList(key(userId, teamId), all.toList()..sort());
  }
}

final milestoneStoreProvider = Provider<MilestoneStore>(
  (ref) => MilestoneStore(ref.watch(sharedPreferencesProvider)),
);
