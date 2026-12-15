import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/theme/theme_providers.dart';

/// Of een trainer al eens op "Aan de slag" ([AppRoutes.onboarding]) is
/// geland, per gebruiker en team, lokaal op dit toestel (zoals `ReviewPrompt`).
///
/// Een nieuwe trainer landt na het inloggen één keer vanzelf op "Aan de slag";
/// daarna opent de app gewoon op de agenda. Geland zijn zet de onboarding
/// niet op voltooid: de checklist blijft open tot de trainer daar "Naar de
/// app" doet.
///
/// De sleutel is die van de oude trainer-intro (`/welkom`): wie die al zag,
/// wordt niet nog eens naar "Aan de slag" gestuurd.
class OnboardingLandingStore {
  OnboardingLandingStore(this._prefs);

  final SharedPreferences _prefs;

  /// Ook in het geheugen: lukt opslaan niet, dan blijft de agenda deze
  /// sessie toch staan (anders stuurt de router je er steeds weer weg).
  final Set<String> _landedThisSession = {};

  static String key(int userId, int teamId) =>
      'onboarding.intro_seen.$userId.$teamId';

  bool isLanded(int userId, int teamId) =>
      _landedThisSession.contains(key(userId, teamId)) ||
      (_prefs.getBool(key(userId, teamId)) ?? false);

  Future<void> markLanded(int userId, int teamId) async {
    _landedThisSession.add(key(userId, teamId));
    await _prefs.setBool(key(userId, teamId), true);
  }

  /// Moet [membership] nog op "Aan de slag" landen? Alleen een trainer van
  /// een echt (geen demo-)team met open onboarding, die er hier nog niet was.
  bool shouldLand(int userId, TeamMembership membership) =>
      membership.isTrainer &&
      membership.onboardingOpen &&
      !membership.team.isDemo &&
      !isLanded(userId, membership.team.id);
}

final onboardingLandingStoreProvider = Provider<OnboardingLandingStore>(
  (ref) => OnboardingLandingStore(ref.watch(sharedPreferencesProvider)),
);

/// Router-regel: wie op de agenda landt (na inloggen met code of maillink,
/// na een teamwissel) terwijl de trainer nog nooit op "Aan de slag" was, gaat
/// daarheen. Het scherm zet zichzelf op geland, dus daarna blijft de agenda
/// staan.
String? onboardingLandingRedirect(Ref ref, String location) {
  if (Uri.parse(location).path != AppRoutes.home) return null;
  final user = ref.read(meProvider).value?.user;
  final membership = ref.read(currentMembershipProvider);
  if (user == null || membership == null) return null;
  return ref
          .read(onboardingLandingStoreProvider)
          .shouldLand(user.id, membership)
      ? AppRoutes.onboarding
      : null;
}
