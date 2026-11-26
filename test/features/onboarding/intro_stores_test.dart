import 'package:assistje/core/session/models/team_membership.dart';
import 'package:assistje/features/onboarding/application/onboarding_intro.dart';
import 'package:assistje/features/onboarding/application/player_intro.dart';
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

  // Zonder dit stuurt de router je na "Later" steeds terug naar de intro.
  test('trainer-intro: opslaan mislukt, toch gezien in deze sessie', () async {
    final store = OnboardingIntroStore(prefs);
    final trainer = TeamMembership.fromJson(
      ApiFixtures.membership(role: 'trainer'),
    );
    final open = trainer.copyWith(onboardingOpen: true);
    expect(store.shouldShow(7, open), isTrue);

    await expectLater(store.markSeen(7, open.team.id), throwsStateError);

    expect(store.isSeen(7, open.team.id), isTrue);
    expect(store.shouldShow(7, open), isFalse);
  });

  test('speler-intro: opslaan mislukt, toch gezien in deze sessie', () async {
    final store = PlayerIntroStore(prefs);
    final player = TeamMembership.fromJson(ApiFixtures.vogelsMembership());

    await expectLater(store.markSeen(7, player.team.id), throwsStateError);

    expect(store.isSeen(7, player.team.id), isTrue);
    expect(store.shouldShow(7, player), isFalse);
  });
}
