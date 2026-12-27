import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../player_management/pm_fixtures.dart';
import '../team/roster_fixtures.dart';

const _detail = 'GET /teams/3/players/14';

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  required Map<String, dynamic> membership,
  int playerId = 14,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership],
    setup: setup,
  );
  unawaited(container.read(routerProvider).push(AppRoutes.player(playerId)));
  await pumpUntilFound(
    tester,
    find.byKey(const ValueKey('player-detail-screen')),
  );
  await tester.pumpAndSettle();
  return (container, backend.http);
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data ?? '';

void main() {
  testWidgets('teamgenoot: kop, badges, seizoen-stats, diensten; geen beheer', (
    tester,
  ) async {
    await _open(
      tester,
      membership: RosterFixtures.membership(),
      setup: (http) => http.on(_detail, 200, RosterFixtures.playerDetail()),
    );

    expect(currentTitle(tester), 'Speler');
    expect(_text(tester, 'player-name'), 'Sam de Vries');
    expect(_text(tester, 'player-position'), 'Centrale middenvelder');
    expect(find.byType(ShirtBadge), findsOneWidget);
    expect(find.byKey(const ValueKey('player-captain')), findsOneWidget);
    expect(find.byKey(const ValueKey('player-guest')), findsNothing);

    expect(find.byKey(const ValueKey('player-manage')), findsNothing);
    expect(find.byKey(const ValueKey('player-vacations')), findsNothing);
    expect(
      find.byKey(const ValueKey('player-standing-absences')),
      findsNothing,
    );

    expect(
      find.byKey(const ValueKey('player-achievement-hattrick_hero')),
      findsOneWidget,
    );
    expect(_text(tester, 'stat-matches'), '8');
    expect(_text(tester, 'stat-wins'), '5');
    expect(_text(tester, 'stat-goals'), '3');
    expect(_text(tester, 'stat-yellow'), '1');
    expect(find.byKey(const ValueKey('stat-green')), findsNothing);
    expect(_text(tester, 'stat-attendance-match'), '88%');
    expect(_text(tester, 'stat-win-pct'), '62,5% gewonnen');
    expect(_text(tester, 'player-duty-vlaggen'), '2×');
  });

  testWidgets('wissel naar carrière toont de carrièrecijfers', (tester) async {
    await _open(
      tester,
      membership: RosterFixtures.membership(),
      setup: (http) => http.on(_detail, 200, RosterFixtures.playerDetail()),
    );

    await tester.ensureVisible(find.text('CARRIÈRE'));
    await tester.tap(find.text('CARRIÈRE'));
    await tester.pumpAndSettle();

    expect(_text(tester, 'stat-matches'), '41');
    expect(_text(tester, 'stat-goals'), '12');
    expect(_text(tester, 'stat-attendance-match'), '84%');

    await tester.tap(find.text('SEIZOEN'));
    await tester.pumpAndSettle();
    expect(_text(tester, 'stat-matches'), '8');
  });

  testWidgets('trainer: e-mail, uitnodiging, vakanties en vaste dagen', (
    tester,
  ) async {
    await _open(
      tester,
      membership: RosterFixtures.membership(
        role: 'trainer',
        features: {'vacations': true},
      ),
      setup: (http) =>
          http.on(_detail, 200, RosterFixtures.managedPlayerDetail()),
    );

    expect(find.byKey(const ValueKey('player-manage')), findsOneWidget);
    expect(_text(tester, 'player-email'), 'sam@example.com');
    expect(_text(tester, 'player-invite'), 'Uitgenodigd op 1 sep. 2026');
    expect(find.byKey(const ValueKey('player-vacation-5')), findsOneWidget);
    expect(find.text('20 okt. 2026 t/m 27 okt. 2026'), findsOneWidget);
    expect(find.text('Skiën'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('player-standing-absences')),
      findsOneWidget,
    );
    expect(find.text('dinsdag'), findsOneWidget);
    // Not off on Thursday: showing it here would read as off too.
    expect(find.text('donderdag'), findsNothing);
  });

  testWidgets('trainer: speler beheren opent bewerken, hier en nu', (
    tester,
  ) async {
    final player = {...PmFixtures.linda(), 'id': 14, 'name': 'Sam de Vries'};
    final (_, http) = await _open(
      tester,
      membership: RosterFixtures.membership(role: 'trainer'),
      setup: (http) => http
        ..on(_detail, 200, RosterFixtures.managedPlayerDetail())
        ..on(
          'GET /teams/3/players',
          200,
          PmFixtures.overview(players: [player]),
        ),
    );

    final open = find.byKey(const ValueKey('player-manage-open'));
    await tester.ensureVisible(open);
    await tester.tap(open);
    await tester.pumpAndSettle();
    // Je bent al op de spelerpagina: die knop hoort hier niet.
    expect(find.byKey(const ValueKey('pm-manage-profile')), findsNothing);
    final before = http.requestsTo(_detail).length;
    await tester.tap(find.byKey(const ValueKey('pm-manage-edit')));
    await tester.pumpAndSettle();
    expect(find.text('Speler bewerken'), findsOneWidget);

    Navigator.of(tester.element(find.text('Speler bewerken'))).pop();
    await tester.pumpAndSettle();
    expect(http.requestsTo(_detail).length, before + 1);
  });

  testWidgets('trainer van een demo-team: geen beheerknop', (tester) async {
    await _open(
      tester,
      membership: PmFixtures.trainerMembership(demo: true),
      setup: (http) =>
          http.on(_detail, 200, RosterFixtures.managedPlayerDetail()),
    );
    expect(find.byKey(const ValueKey('player-manage')), findsOneWidget);
    expect(find.byKey(const ValueKey('player-manage-open')), findsNothing);
  });

  testWidgets('trainer: blessure namens de speler aanzetten', (tester) async {
    final (_, http) = await _open(
      tester,
      membership: RosterFixtures.membership(
        role: 'trainer',
        features: {'injuries': true},
      ),
      setup: (http) => http
        ..on(_detail, 200, RosterFixtures.managedPlayerDetail())
        ..on('PATCH /teams/3/players/14/injury', 200, {
          'data': {'player_id': 14, 'is_injured': true},
        }),
    );

    expect(find.byKey(const ValueKey('player-injury')), findsOneWidget);
    expect(find.text('Geblesseerd'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('player-injury-switch')),
    );
    await tester.tap(find.byKey(const ValueKey('player-injury-switch')));
    await tester.pumpAndSettle();

    final patch = http.requestsTo('PATCH /teams/3/players/14/injury').single;
    expect(patch.body, {'is_injured': true});
    expect(find.textContaining('staat als geblesseerd'), findsOneWidget);
  });

  testWidgets('trainer: blessure mislukt → schakelaar springt terug', (
    tester,
  ) async {
    await _open(
      tester,
      membership: RosterFixtures.membership(
        role: 'trainer',
        features: {'injuries': true},
      ),
      setup: (http) => http
        ..on(_detail, 200, RosterFixtures.managedPlayerDetail())
        ..on('PATCH /teams/3/players/14/injury', 500, {'message': 'Kapot.'}),
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('player-injury-switch')),
    );
    await tester.tap(find.byKey(const ValueKey('player-injury-switch')));
    await tester.pumpAndSettle();

    expect(find.text('Geblesseerd'), findsOneWidget);
    expect(find.text('Blessure aanpassen mislukt'), findsOneWidget);
  });

  testWidgets(
    'speler met een account: geen blessureschakelaar, tenzij hij geblesseerd staat',
    (tester) async {
      Map<String, dynamic> withAccount({required bool injured}) {
        final body = RosterFixtures.managedPlayerDetail();
        ((body['data'] as Map<String, dynamic>)['player']
              as Map<String, dynamic>)
          ..['has_account'] = true
          ..['is_injured'] = injured;
        return body;
      }

      await _open(
        tester,
        membership: RosterFixtures.membership(
          role: 'trainer',
          features: {'injuries': true},
        ),
        setup: (http) => http.on(_detail, 200, withAccount(injured: false)),
      );
      expect(find.byKey(const ValueKey('player-injury')), findsNothing);

      await _open(
        tester,
        membership: RosterFixtures.membership(
          role: 'trainer',
          features: {'injuries': true},
        ),
        setup: (http) => http.on(_detail, 200, withAccount(injured: true)),
      );
      // Fit melden mag de trainer wel.
      expect(find.byKey(const ValueKey('player-injury')), findsOneWidget);
    },
  );

  testWidgets('zonder feature injuries geen blessurekaart', (tester) async {
    await _open(
      tester,
      membership: RosterFixtures.membership(role: 'trainer'),
      setup: (http) =>
          http.on(_detail, 200, RosterFixtures.managedPlayerDetail()),
    );
    expect(find.byKey(const ValueKey('player-injury')), findsNothing);
  });

  testWidgets('sport zonder scorers en met groene kaarten', (tester) async {
    await _open(
      tester,
      membership: RosterFixtures.membership(
        sport: {
          ...RosterFixtures.footballSport(),
          'key': 'hockey',
          'field_variant': 'hockey',
          'tracks_scorers': false,
          'positions': <String, String>{},
          'card_types': [
            {'value': 'green', 'label': 'Groene kaart'},
            {'value': 'yellow', 'label': 'Gele kaart'},
          ],
        },
      ),
      setup: (http) => http.on(_detail, 200, RosterFixtures.playerDetail()),
    );

    expect(find.byKey(const ValueKey('stat-goals')), findsNothing);
    expect(find.byKey(const ValueKey('stat-green')), findsOneWidget);
    expect(find.byKey(const ValueKey('stat-red')), findsNothing);
    // Onbekende positiecode: de code zelf.
    expect(_text(tester, 'player-position'), 'CM');
  });

  testWidgets('onbekende speler: foutmelding en opnieuw proberen', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      membership: RosterFixtures.membership(),
      playerId: 99,
      setup: (http) =>
          http.on('GET /teams/3/players/99', 404, {'message': 'Weg.'}),
    );

    expect(currentTitle(tester), 'Speler');
    expect(find.byKey(const ValueKey('player-error')), findsOneWidget);
    expect(
      find.text('Deze speler bestaat niet (meer) in dit team.'),
      findsOneWidget,
    );

    http.on('GET /teams/3/players/99', 200, RosterFixtures.playerDetail());
    await tester.tap(find.byKey(const ValueKey('player-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('player-header')), findsOneWidget);
  });

  testWidgets('nieuwe stijl: badge met de getekende titel, vakanties met het '
      'getekende eiland', (tester) async {
    await _open(
      tester,
      membership: RosterFixtures.membership(
        role: 'trainer',
        features: {'vacations': true},
      ),
      setup: (http) =>
          http.on(_detail, 200, RosterFixtures.managedPlayerDetail()),
    );

    final vacations = find.byKey(const ValueKey('player-vacations'));
    expect(
      find.descendant(
        of: vacations,
        matching: find.byWidgetPredicate(
          (w) => w is Glyph && w.name == GlyphName.vacation,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('nieuwe stijl: prestatie als tekening in plaats van emoji', (
    tester,
  ) async {
    await _open(
      tester,
      membership: RosterFixtures.membership(),
      setup: (http) => http.on(_detail, 200, RosterFixtures.playerDetail()),
    );

    final badge = find.byKey(
      const ValueKey('player-achievement-hattrick_hero'),
    );
    expect(
      find.descendant(
        of: badge,
        matching: find.byWidgetPredicate(
          (w) => w is Glyph && w.name == GlyphName.medal,
        ),
      ),
      findsOneWidget,
    );
    expect(find.descendant(of: badge, matching: find.text('🥇')), findsNothing);

    // De stat-rijen met de getekende iconen (`PersonalStats.tsx`).
    Glyph statGlyph(String key) =>
        tester.widget<Glyph>(find.byKey(ValueKey('stat-glyph-$key')));
    expect(statGlyph('goals').name, GlyphName.football);
    expect(statGlyph('assists').name, GlyphName.target);
    expect(statGlyph('clean-sheets').name, GlyphName.shield);
    expect(statGlyph('motm').name, GlyphName.medal);
  });

  testWidgets('a tap on an achievement explains it and shows who has it', (
    tester,
  ) async {
    await _open(
      tester,
      membership: RosterFixtures.membership(),
      setup: (http) => http
        ..on(_detail, 200, RosterFixtures.playerDetail())
        ..on('GET /teams/3/hall-of-fame', 200, {
          'data': {
            'players_with_badges': [
              for (final (id, name) in [
                (14, 'Sam de Vries'),
                (22, 'Joris Bakker'),
              ])
                {
                  'player_id': id,
                  'name': name,
                  'badges': [
                    {
                      'key': 'hattrick_hero',
                      'icon': '🥇',
                      'label': 'Hattrick hero',
                    },
                  ],
                },
            ],
          },
        }),
    );
    final badge = find.byKey(
      const ValueKey('player-achievement-hattrick_hero'),
    );
    await tester.ensureVisible(badge);
    await tester.pumpAndSettle();
    await tester.tap(badge);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('hof-explanation')), findsOneWidget);
    expect(find.byKey(const ValueKey('hof-holder-14')), findsOneWidget);
    expect(find.byKey(const ValueKey('hof-holder-22')), findsOneWidget);
  });
}
