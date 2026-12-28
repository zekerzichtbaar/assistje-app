import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../profile/profile_fixtures.dart';
import '../stats/stats_fixtures.dart';
import 'hall_of_fame_fixtures.dart';

/// De Ranking als `HallOfFame.tsx` en `TitleIcon.tsx`: tekeningen en podium.
Future<ProviderContainer> _open(
  WidgetTester tester, {
  Map<String, dynamic>? data,
}) async {
  final (container, _) = await pumpSignedIn(
    tester,
    teams: [
      {
        ...ApiFixtures.membership(features: {'stats': true}),
        'sport': StatsFixtures.footballSport(),
      },
    ],
    setup: (http) => http.on('GET /teams/3/hall-of-fame', 200, {
      'data': data ?? HallOfFameFixtures.data(),
    }),
  );
  container.read(routerProvider).go(AppRoutes.hallOfFame);
  await pumpUntilFound(tester, find.byKey(const ValueKey('hof-screen')));
  await tester.pumpAndSettle();
  return container;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _glyph(GlyphName name, {GlyphTone? tone}) => find.byWidgetPredicate(
  (w) => w is Glyph && w.name == name && (tone == null || w.tone == tone),
);

void main() {
  testWidgets('ranglijst: getekende iconen en het podium op sokkels', (
    tester,
  ) async {
    final container = await _open(tester);

    // Kop: de titel in Archivo Black zonder icoon (bord Ranglijst);
    // ranglijsten: bal, vlag en medaille.
    expect(
      find.descendant(
        of: _key('hof-screen'),
        matching: find.byType(MarkedTitle),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('hof-screen'),
        matching: _glyph(GlyphName.ranking),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: _key('hof-top-scorers'),
        matching: _glyph(GlyphName.football),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('hof-top-flaggers'),
        matching: _glyph(GlyphName.flag),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('hof-top-motm'),
        matching: _glyph(GlyphName.medal),
      ),
      findsOneWidget,
    );

    // Podium (bouwsteen): met één speler alleen de winnaar, met "1E".
    final scorers = _key('hof-top-scorers');
    expect(
      find.descendant(of: scorers, matching: find.byType(Podium)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: scorers, matching: _key('podium-1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: scorers, matching: _key('podium-2')),
      findsNothing,
    );
    expect(
      find.descendant(of: scorers, matching: find.text('1E')),
      findsOneWidget,
    );
    // Op de eerste plek de voornaam; geen medaille-emoji.
    expect(
      find.descendant(of: scorers, matching: find.text('Sam')),
      findsOneWidget,
    );
    expect(find.text('🥇'), findsNothing);

    // Tik op de speler op het podium opent de speler.
    await _tap(
      tester,
      find.descendant(
        of: _key('hof-top-flaggers'),
        matching: _key('hof-leader-22'),
      ),
    );
    expect(container.read(routerProvider).state.uri.path, '/players/22');
  });

  testWidgets('podium 2-1-3, plek 4+ als stickergroep, "Jij" in geel', (
    tester,
  ) async {
    // Jij bent speler 34 (ProfileFixtures.player) en staat op plek 5.
    final names = ['Sem', 'Ruben', 'Mila', 'Joris', 'Ik', 'Noor'];
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [
        {
          ...ApiFixtures.membership(features: {'stats': true}),
          'sport': StatsFixtures.footballSport(),
        },
      ],
      setup: (http) => http
        ..on('GET /teams/3/hall-of-fame', 200, {
          'data': HallOfFameFixtures.data({
            'top_scorers': [
              for (final (i, name) in names.indexed)
                {
                  'player_id': i == 4 ? 34 : 100 + i,
                  'name': name,
                  'goals': 14 - 2 * i,
                  'avatar_url': null,
                },
            ],
            'top_motm': [
              {'player_id': 34, 'name': 'Ik', 'wins': 3, 'avatar_url': null},
            ],
          }),
        })
        ..on('GET /teams/3/profile', 200, ProfileFixtures.profile()),
    );
    container.read(routerProvider).go(AppRoutes.hallOfFame);
    await pumpUntilFound(tester, find.byKey(const ValueKey('hof-screen')));
    await tester.pumpAndSettle();

    final scorers = _key('hof-top-scorers');
    Finder inScorers(Finder f) => find.descendant(of: scorers, matching: f);

    // Volgorde op het podium: 2e links, winnaar midden, 3e rechts.
    final x = [
      for (final rank in [2, 1, 3])
        tester.getCenter(inScorers(_key('podium-$rank'))).dx,
    ];
    expect(x[0] < x[1] && x[1] < x[2], isTrue);
    expect(
      find.descendant(of: _key('podium-1'), matching: find.text('Sem')).first,
      findsOneWidget,
    );
    expect(
      find.descendant(of: _key('podium-2'), matching: find.text('Ruben')).first,
      findsOneWidget,
    );
    expect(
      find.descendant(of: _key('podium-3'), matching: find.text('Mila')).first,
      findsOneWidget,
    );

    // Op het podium van Speler van de wedstrijd ben jij de winnaar: "JIJ"
    // als geel label in plaats van je naam.
    final motm = _key('hof-top-motm');
    final youTag = find.descendant(of: motm, matching: find.byType(YouTag));
    expect(youTag, findsOneWidget);
    final tagBox = tester.widget<Container>(
      find.descendant(of: youTag, matching: find.byType(Container)).first,
    );
    expect((tagBox.decoration! as BoxDecoration).color, AssistjeDesign.sun);

    // Elke ranglijst is één witte kaart; plek 4+ komt achter de knop in
    // dezelfde kaart, met een gestippelde lijn tussen de rijen, maar niet
    // tegen jouw gele sticker aan (zoals de Poule).
    await _tap(tester, _key('hof-top-scorers-toggle'));
    final group = inScorers(find.byType(AppCard));
    expect(group, findsOneWidget);
    // Plek 4 (Joris), 5 (jij) en 6 (Noor): de lijn boven plek 4 en onder
    // plek 6, niet naast jouw sticker.
    expect(
      find.descendant(of: group, matching: _key('sticker-divider')),
      findsNWidgets(2),
    );
    // Jouw rij (plek 5): je naam plus het label "Jij" in de zon-gele
    // sticker van de andere lijsten (inkrand, ronding 12, kleine schaduw).
    final me = inScorers(_key('hof-leader-34'));
    expect(find.descendant(of: me, matching: find.text('Ik')), findsOneWidget);
    expect(
      find.descendant(of: me, matching: find.byType(YouTag)),
      findsOneWidget,
    );
    final sticker = find.descendant(of: me, matching: _key('hof-rest-mine'));
    expect(sticker, findsOneWidget);
    final material = tester.widget<Material>(
      find.descendant(of: sticker, matching: find.byType(Material)).first,
    );
    expect(material.color, AssistjeDesign.sun);
    final shape = material.shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, const BorderRadius.all(Radius.circular(12)));
    expect(shape.side.color, AssistjeDesign.ink);
    expect(shape.side.width, AssistjeDesign.stickerBorder);
    final lift =
        tester.widget<DecoratedBox>(sticker).decoration as BoxDecoration;
    expect(lift.boxShadow, isNotEmpty);
    // Van de kaartrand af (geen balk van rand tot rand).
    expect(
      tester.getRect(sticker).left - tester.getRect(group).left,
      greaterThan(4),
    );
    // De andere rijen zonder sticker en zonder label.
    final other = inScorers(_key('hof-leader-103'));
    expect(
      find.descendant(of: other, matching: _key('hof-rest-mine')),
      findsNothing,
    );
    expect(
      find.descendant(of: other, matching: find.byType(YouTag)),
      findsNothing,
    );

    // Schermlezer: elke plek en elke rij is een eigen knop met een tikactie.
    expect(
      tester.getSemantics(inScorers(_key('podium-2'))),
      isSemantics(isButton: true, hasTapAction: true),
    );
    final row = tester.getSemantics(
      find.descendant(
        of: inScorers(_key('hof-leader-103')),
        matching: find.byType(InkWell),
      ),
    );
    expect(row, isSemantics(isButton: true, hasTapAction: true));
    expect(row.label, startsWith('4, Joris'));
    final mine = tester.getSemantics(
      find.descendant(of: me, matching: find.byType(InkWell)),
    );
    expect(mine.label, startsWith('5, Jij, Ik'));
    tester.semantics.tap(find.semantics.byLabel(row.label));
    await tester.pumpAndSettle();
    expect(container.read(routerProvider).state.uri.path, '/players/103');
  });

  testWidgets(
    'lange ranglijst: vanaf plek 4 achter "Toon volledige ranglijst"',
    (tester) async {
      await _open(
        tester,
        data: HallOfFameFixtures.data({
          'top_scorers': [
            for (var i = 1; i <= 6; i++)
              {
                'player_id': 100 + i,
                'name': 'Speler $i',
                'goals': 10 - i,
                'avatar_url': null,
              },
          ],
        }),
      );

      Finder leader(int id) => find.descendant(
        of: _key('hof-top-scorers'),
        matching: _key('hof-leader-$id'),
      );
      expect(leader(101), findsOneWidget);
      expect(leader(103), findsOneWidget);
      expect(leader(104), findsNothing);
      expect(find.text('Toon volledige ranglijst (+3)'), findsOneWidget);
      expect(_key('hof-top-flaggers-toggle'), findsNothing);

      await _tap(tester, _key('hof-top-scorers-toggle'));
      expect(leader(104), findsOneWidget);
      expect(leader(106), findsOneWidget);
      expect(find.text('Verberg ranglijst'), findsOneWidget);

      await _tap(tester, _key('hof-top-scorers-toggle'));
      expect(leader(104), findsNothing);
    },
  );

  testWidgets('mijlpalen: titels en prestaties met TitleIcon', (tester) async {
    final rich = HallOfFameFixtures.rich();
    await _open(
      tester,
      data: {
        ...rich,
        'titles': [
          ...rich['titles'] as List,
          {
            'key': 'topscorer',
            'label': 'Topscorer',
            'icon': '⚽',
            'group': 'season',
            'holder': {
              'player_id': 22,
              'name': 'Joris Bakker',
              'avatar_url': null,
            },
            'holders': <Object>[],
            'value': '4',
            'caption': 'goals',
          },
          {
            'key': 'muurtje',
            'label': 'Muurtje',
            'icon': '🧱',
            'group': 'season',
            'holder': null,
            'holders': <Object>[],
            'value': null,
            'caption': 'blocks',
          },
        ],
      },
    );

    // De tablabels staan in hoofdletters.
    await _tap(tester, find.text('MIJLPALEN'));

    // Koppen: trofee (titels en erelijst), vuur (op dit moment), zegel.
    expect(
      find.descendant(
        of: _key('hof-titles'),
        matching: _glyph(GlyphName.trophy),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('hof-titles-now'),
        matching: _glyph(GlyphName.fire),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _key('hof-badges'), matching: _glyph(GlyphName.seal)),
      findsOneWidget,
    );

    // Een titel met tekening: in kleur als iemand hem heeft, stil zonder.
    expect(
      find.descendant(
        of: _key('hof-title-season-topscorer'),
        matching: _glyph(GlyphName.crown, tone: GlyphTone.color),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('hof-title-season-muurtje'),
        matching: _glyph(GlyphName.shield, tone: GlyphTone.quiet),
      ),
      findsOneWidget,
    );
    // Zonder tekening: de emoji, grijs en vervaagd zolang niemand hem heeft.
    expect(
      find.ancestor(of: find.text('🧱'), matching: find.byType(TitleIcon)),
      findsWidgets,
    );
    expect(
      find.ancestor(
        of: find.text('🧱').first,
        matching: find.byType(ColorFiltered),
      ),
      findsOneWidget,
    );

    // Prestatie: de medaille in het label, geen emoji meer ervoor.
    expect(
      find.descendant(
        of: _key('hof-badge-hattrick_hero'),
        matching: _glyph(GlyphName.medal),
      ),
      findsOneWidget,
    );
    expect(find.text('Hattrick hero'), findsOneWidget);
    expect(find.text('🥇 Hattrick hero'), findsNothing);

    // Erelijst: de titel zonder tekening houdt zijn emoji.
    expect(
      find.descendant(
        of: _key('hof-award-1-top_scorer'),
        matching: find.byType(TitleIcon),
      ),
      findsOneWidget,
    );
  });
}
