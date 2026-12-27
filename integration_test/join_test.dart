// e2e-rol: trainer
//
// Flow 8: a new player opens the team link, taps his name, joins with a new
// address, accepts the terms and declines the first training. The trainer
// account from the header line only fetches the link and checks the result.
import 'package:assistje/core/deep_links/deep_link_handler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/api.dart';
import 'support/app.dart';
import 'support/fixture.dart';
import 'support/waits.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Finder key(String k) => find.byKey(ValueKey(k));

  testWidgets('nieuwe speler: teamlink → naam → adres → afmelden', (
    tester,
  ) async {
    final fixture = E2eFixture.current;
    final team = 'teams/${fixture.teamId}';
    final training = fixture.trainingUpcoming;

    // The seed has no team link: make one, as the trainer.
    final login = E2eLogin.forRole('trainer');
    final trainer = await apiAs(login.email, login.code);
    final link = await makeTeamlink(trainer, fixture.teamId);

    final container = await startApp(tester);
    await waitFor(tester, key('login-email'));
    await container.read(deepLinkHandlerProvider).handleUri(link);

    final names = byKeyPrefix('join-player-');
    await waitFor(tester, names);
    final playerId = int.parse(
      (tester.widget(names.first).key! as ValueKey<String>).value.split('-')[2],
    );
    await tapOn(tester, names);
    await tapOn(tester, key('join-claim-yes'));
    await enterInto(
      tester,
      key('join-email'),
      'speler-${DateTime.now().millisecondsSinceEpoch}@example.test',
    );
    await tapOn(tester, key('join-submit'));

    await waitFor(
      tester,
      key('agenda-screen'),
      timeout: const Duration(seconds: 30),
    );
    await acceptTerms(tester);

    final absent = find.descendant(
      of: key('e-$training'),
      matching: key('b4-rsvp-absent'),
    );
    await scrollTo(tester, absent, within: key('agenda-screen'));
    await tapOn(tester, absent);
    await giveAbsenceReason(tester);
    await pumpFor(tester, const Duration(seconds: 2));

    // What the trainer sees: this player, declined.
    final list = await trainer.get<Map<String, Object?>>(
      '$team/events/$training/attendance',
    );
    final row = ((list.data!['data']! as Map)['rows']! as List)
        .cast<Map<String, Object?>>()
        .singleWhere((r) => r['player_id'] == playerId);
    expect(row['status'], 'absent');
  });
}
