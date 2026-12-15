import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/theme/theme_providers.dart';

/// De schermen met een eenmalige Daan-tip bij het eerste bezoek: de uitleg
/// die vroeger in de trainer-intro (`/welkom`) stond.
enum ScreenTip { fines, lineup }

/// Of een nieuwe trainer de Daan-tip van een scherm ([ScreenTip]) nog moet
/// zien, per gebruiker en team, lokaal op dit toestel (zoals `RsvpTipStore`).
///
/// Alleen een trainer die voor het eerst op "Aan de slag" landt, krijgt ze
/// ([markNewTrainer]): dat is wie net een team aanmaakte en de oude intro
/// niet zag. Een bestaande trainer, een speler en een demo-team krijgen ze
/// nooit. "Begrepen" of een tik op de tip zet hem op "gezien" ([markSeen]);
/// daarna komt hij niet terug, ook niet na een herstart.
class ScreenTipStore {
  ScreenTipStore(this._prefs);

  final SharedPreferences _prefs;

  /// Ook in het geheugen: lukt opslaan niet, dan blijft de tip deze sessie
  /// toch weg.
  final Set<String> _seenThisSession = {};

  static String pendingKey(ScreenTip tip, int userId, int teamId) =>
      'onboarding.tip_pending.${tip.name}.$userId.$teamId';

  static String seenKey(ScreenTip tip, int userId, int teamId) =>
      'onboarding.tip_seen.${tip.name}.$userId.$teamId';

  bool isSeen(ScreenTip tip, int userId, int teamId) =>
      _seenThisSession.contains(seenKey(tip, userId, teamId)) ||
      (_prefs.getBool(seenKey(tip, userId, teamId)) ?? false);

  bool isPending(ScreenTip tip, int userId, int teamId) =>
      _prefs.getBool(pendingKey(tip, userId, teamId)) ?? false;

  /// Een trainer van [membership] landt voor het eerst op "Aan de slag": alle
  /// tips die hij nog niet zag, moeten nog.
  Future<void> markNewTrainer(int userId, TeamMembership membership) async {
    if (!membership.isTrainer || membership.team.isDemo) return;
    final teamId = membership.team.id;
    for (final tip in ScreenTip.values) {
      if (isSeen(tip, userId, teamId)) continue;
      await _prefs.setBool(pendingKey(tip, userId, teamId), true);
    }
  }

  Future<void> markSeen(ScreenTip tip, int userId, int teamId) async {
    _seenThisSession.add(seenKey(tip, userId, teamId));
    await _prefs.setBool(seenKey(tip, userId, teamId), true);
    await _prefs.remove(pendingKey(tip, userId, teamId));
  }

  bool shouldShow(ScreenTip tip, int userId, TeamMembership membership) =>
      !membership.team.isDemo &&
      isPending(tip, userId, membership.team.id) &&
      !isSeen(tip, userId, membership.team.id);
}

final screenTipStoreProvider = Provider<ScreenTipStore>(
  (ref) => ScreenTipStore(ref.watch(sharedPreferencesProvider)),
);

/// Moet de ingelogde gebruiker de tip van [tip] in het huidige team zien?
bool shouldShowScreenTip(WidgetRef ref, ScreenTip tip) {
  final user = ref.read(meProvider).value?.user;
  final membership = ref.read(currentMembershipProvider);
  if (user == null || membership == null) return false;
  return ref.read(screenTipStoreProvider).shouldShow(tip, user.id, membership);
}

/// "Begrepen" of een tik op de tip: klaar in het huidige team. Een fout bij
/// opslaan is niet erg (deze sessie blijft hij weg).
Future<void> markScreenTipSeen(WidgetRef ref, ScreenTip tip) async {
  final user = ref.read(meProvider).value?.user;
  final membership = ref.read(currentMembershipProvider);
  if (user == null || membership == null) return;
  try {
    await ref
        .read(screenTipStoreProvider)
        .markSeen(tip, user.id, membership.team.id);
  } on Object {
    // Zie hierboven.
  }
}
