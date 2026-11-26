import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/theme/theme_providers.dart';

/// Of de trainer-intro ([AppRoutes.intro]) al gezien is, per gebruiker en
/// team, lokaal op dit toestel (zoals `ReviewPrompt`).
///
/// "Gezien" zet de onboarding niet op voltooid: de checklist "Aan de slag"
/// blijft open tot de trainer daar "Naar de app" doet.
class OnboardingIntroStore {
  OnboardingIntroStore(this._prefs);

  final SharedPreferences _prefs;

  /// Ook in het geheugen: lukt opslaan niet, dan blijft de intro deze
  /// sessie toch weg (anders stuurt de router je er steeds naar terug).
  final Set<String> _seenThisSession = {};

  static String key(int userId, int teamId) =>
      'onboarding.intro_seen.$userId.$teamId';

  bool isSeen(int userId, int teamId) =>
      _seenThisSession.contains(key(userId, teamId)) ||
      (_prefs.getBool(key(userId, teamId)) ?? false);

  Future<void> markSeen(int userId, int teamId) async {
    _seenThisSession.add(key(userId, teamId));
    await _prefs.setBool(key(userId, teamId), true);
  }

  /// Krijgt [membership] de trainer-intro? Alleen een trainer van een echt
  /// (geen demo-)team met open onboarding, die hem hier nog niet zag.
  bool shouldShow(int userId, TeamMembership membership) =>
      membership.isTrainer &&
      membership.onboardingOpen &&
      !membership.team.isDemo &&
      !isSeen(userId, membership.team.id);
}

final onboardingIntroStoreProvider = Provider<OnboardingIntroStore>(
  (ref) => OnboardingIntroStore(ref.watch(sharedPreferencesProvider)),
);

/// Router-regel: wie op de agenda landt (na inloggen, activeren of een
/// teamwissel) terwijl de trainer-intro nog moet, gaat naar de intro.
/// Daarna (overslaan of afronden) is hij gezien en blijft de agenda staan.
String? introRedirect(Ref ref, String location) {
  if (Uri.parse(location).path != AppRoutes.home) return null;
  final user = ref.read(meProvider).value?.user;
  final membership = ref.read(currentMembershipProvider);
  if (user == null || membership == null) return null;
  return ref.read(onboardingIntroStoreProvider).shouldShow(user.id, membership)
      ? AppRoutes.intro
      : null;
}
