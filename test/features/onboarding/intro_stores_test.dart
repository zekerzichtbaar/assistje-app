import 'package:assistje/core/session/models/team_membership.dart';
import 'package:assistje/features/agenda/application/rsvp_tip.dart';
import 'package:assistje/features/onboarding/application/onboarding_landing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/api_fixtures.dart';

/// Opslaan lukt nooit (schijf vol, platformfout); er staat niets.
class _BrokenPrefs extends Mock implements SharedPreferences {}

void main() {
  late _BrokenPrefs prefs;

  setUp(() {
    prefs = _BrokenPrefs();
    when(() => prefs.getBool(any())).thenReturn(null);
    when(
      () => prefs.setBool(any(), any()),
    ).thenThrow(StateError('opslaan mislukt'));
    when(() => prefs.remove(any())).thenThrow(StateError('opslaan mislukt'));
  });

  // Zonder dit stuurt de router je vanaf de agenda steeds terug naar
  // "Aan de slag".
  test('landen op "Aan de slag": opslaan mislukt, toch geland in deze '
      'sessie', () async {
    final store = OnboardingLandingStore(prefs);
    final trainer = TeamMembership.fromJson(
      ApiFixtures.membership(role: 'trainer'),
    );
    final open = trainer.copyWith(onboardingOpen: true);
    expect(store.shouldLand(7, open), isTrue);

    await expectLater(store.markLanded(7, open.team.id), throwsStateError);

    expect(store.isLanded(7, open.team.id), isTrue);
    expect(store.shouldLand(7, open), isFalse);
  });

  test('Daan-tip in de agenda: opslaan mislukt, toch gezien in deze '
      'sessie', () async {
    final store = RsvpTipStore(prefs);
    final player = TeamMembership.fromJson(ApiFixtures.vogelsMembership());

    await expectLater(store.markSeen(7, player.team.id), throwsStateError);

    expect(store.isSeen(7, player.team.id), isTrue);
    expect(store.shouldShow(7, player), isFalse);
  });
}
