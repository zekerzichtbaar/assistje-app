// e2e-rol: player
//
// Flow 10: a parent already has a child in one team and opens the link of
// another team: with the same account, and with another name in that team.
import 'package:assistje/core/deep_links/deep_link_handler.dart';
import 'package:assistje/core/session/session_providers.dart';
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

  testWidgets('ouder: tweede kind in een ander team, met een eigen naam', (
    tester,
  ) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final email = 'trainer-$stamp@example.test';
    await signUpTeam(email: email, club: 'Jeugdclub $stamp');
    final trainer = await apiAs(email, await mailedCode(email));
    final trainerMe = await trainer.get<Map<String, Object?>>('me');
    final second =
        (((((trainerMe.data!['data']! as Map)['teams']! as List).single
                    as Map)['team']!
                as Map)['id']!)
            as int;
    final link = await makeTeamlink(trainer, second);

    final container = await startSignedIn(tester, role: 'player');
    final first = container.read(currentMembershipProvider)!;
    await container.read(deepLinkHandlerProvider).handleUri(link);

    await tapOn(tester, key('join-account-yes'));
    await tapOn(tester, key('join-role-player'));
    await enterInto(tester, key('join-name'), 'Kim Tweede');
    await tapOn(tester, key('join-next'));

    await waitUntil(
      tester,
      () => container.read(currentMembershipProvider)?.team.id == second,
      what: 'in het tweede team',
      timeout: const Duration(seconds: 30),
    );
    await waitFor(tester, key('agenda-screen'));

    final names = {
      for (final m in container.read(meProvider).value!.teams)
        m.team.id: m.playerName,
    };
    expect(names[second], 'Kim Tweede');
    expect(names[first.team.id], isNotNull);
    expect(names[first.team.id], first.playerName);

    // The trainer sees the child, not the parent.
    final players = await trainer.get<Object?>('teams/$second/players');
    expect('${players.data}', contains('Kim Tweede'));
  });
}
