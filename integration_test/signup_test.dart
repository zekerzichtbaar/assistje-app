// Flow 9: a new trainer signs up a team with a club that is not in the list,
// enters the code from the mail and lands on "Aan de slag" with a team link to share.
import 'package:assistje/core/api/api_client.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/app.dart';
import 'support/fixture.dart';
import 'support/waits.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Finder key(String k) => find.byKey(ValueKey(k));

  testWidgets('nieuwe trainer: team aanmelden → code → Aan de slag', (
    tester,
  ) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final email = 'trainer-$stamp@example.test';
    final club = 'Testclub $stamp';
    final container = await startApp(tester);

    // Step 1: sport, club and team.
    await tapOn(tester, key('login-signup'));
    await tapOn(tester, key('signup-sport-football'));
    await tapOn(tester, key('signup-club-not-listed'));
    await enterInto(tester, key('signup-club-name'), club);
    await tapOn(tester, key('signup-club-done'));
    await enterInto(tester, key('signup-designation'), '3');
    await tapOn(tester, key('signup-next'));

    // Step 2: who you are.
    await enterInto(tester, key('signup-name'), 'Tim Trainer');
    await enterInto(tester, key('signup-email'), email);
    await tapOn(tester, key('signup-consent'));
    await tapOn(tester, key('signup-terms'));
    await tapOn(tester, key('signup-next'));

    // Step 3: trainings. No day is chosen up front: pick Tuesday.
    await tapOn(tester, key('signup-day-2'));
    await tapOn(tester, key('signup-trainings-continue'));

    await waitFor(
      tester,
      key('signup-code'),
      timeout: const Duration(seconds: 30),
    );
    await enterInto(tester, key('login-code'), await mailedCode(email));

    await waitFor(
      tester,
      key('onboarding-screen'),
      timeout: const Duration(seconds: 30),
    );
    await acceptTerms(tester);
    await waitFor(tester, key('onboarding-invite-share'));

    final me = await container.read(apiClientProvider).get('/me');
    expect('$me', contains(club));
  });
}
