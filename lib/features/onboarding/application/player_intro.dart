import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/theme/theme_providers.dart';

/// De speler-intro ([AppRoutes.playerIntro]) na het joinen van een team,
/// per gebruiker en team, lokaal op dit toestel (zoals
/// `OnboardingIntroStore`).
///
/// Een geslaagde join (teamlink, bevestigmail of uitnodiging) zet hem op
/// "moet nog" ([markJoined]); verlaten ("Later", Android-terug of "Naar de
/// app") op "gezien" ([markSeen]). Een gewone login zet niets, dus een
/// bestaande speler krijgt hem nooit.
class PlayerIntroStore {
  PlayerIntroStore(this._prefs);

  final SharedPreferences _prefs;

  /// Ook in het geheugen: lukt opslaan niet, dan blijft de intro deze
  /// sessie toch weg (anders stuurt de router je er steeds naar terug).
  final Set<String> _seenThisSession = {};

  static String pendingKey(int userId, int teamId) =>
      'onboarding.player_intro_pending.$userId.$teamId';

  static String seenKey(int userId, int teamId) =>
      'onboarding.player_intro_seen.$userId.$teamId';

  /// Alleen spelers van een echt team: een trainer heeft zijn eigen intro,
  /// een toeschouwer meldt zich niet aan of af.
  static bool appliesTo(TeamMembership membership) =>
      membership.role == TeamRole.player && !membership.team.isDemo;

  bool isSeen(int userId, int teamId) =>
      _seenThisSession.contains(seenKey(userId, teamId)) ||
      (_prefs.getBool(seenKey(userId, teamId)) ?? false);

  bool isPending(int userId, int teamId) =>
      _prefs.getBool(pendingKey(userId, teamId)) ?? false;

  /// Na een geslaagde join van [membership].
  Future<void> markJoined(int userId, TeamMembership membership) async {
    final teamId = membership.team.id;
    if (!appliesTo(membership) || isSeen(userId, teamId)) return;
    await _prefs.setBool(pendingKey(userId, teamId), true);
  }

  Future<void> markSeen(int userId, int teamId) async {
    _seenThisSession.add(seenKey(userId, teamId));
    await _prefs.setBool(seenKey(userId, teamId), true);
    await _prefs.remove(pendingKey(userId, teamId));
  }

  bool shouldShow(int userId, TeamMembership membership) =>
      appliesTo(membership) &&
      isPending(userId, membership.team.id) &&
      !isSeen(userId, membership.team.id);
}

final playerIntroStoreProvider = Provider<PlayerIntroStore>(
  (ref) => PlayerIntroStore(ref.watch(sharedPreferencesProvider)),
);

/// Router-regel: een speler die net lid werd en op de agenda landt, gaat
/// eerst eenmalig door de speler-intro.
String? playerIntroRedirect(Ref ref, String location) {
  if (Uri.parse(location).path != AppRoutes.home) return null;
  final user = ref.read(meProvider).value?.user;
  final membership = ref.read(currentMembershipProvider);
  if (user == null || membership == null) return null;
  return ref.read(playerIntroStoreProvider).shouldShow(user.id, membership)
      ? AppRoutes.playerIntro
      : null;
}
