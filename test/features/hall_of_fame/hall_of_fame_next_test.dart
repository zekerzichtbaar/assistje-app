import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/glyph.dart';
import 'package:assistje/features/stats/presentation/widgets/title_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../stats/stats_fixtures.dart';
import 'hall_of_fame_fixtures.dart';

/// De Ranking in de nieuwe stijl (`HallOfFame.tsx`, `TitleIcon.tsx`).
Future<ProviderContainer> _open(
  WidgetTester tester, {
  Map<String, dynamic>? data,
}) async {
  final (container, _) = await pumpSignedIn(
    tester,
    design: AppDesign.next,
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

    // Kop: het Ranking-icoon; kaarten: bal, vlag en medaille.
    expect(
      find.descendant(
        of: _key('hof-screen'),
        matching: _glyph(GlyphName.ranking),
      ),
      findsOneWidget,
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

    // Podium: drie sokkels met het plaatsnummer, ook als er één speler is.
    final scorers = _key('hof-top-scorers');
    for (final rank in [1, 2, 3]) {
      expect(
        find.descendant(of: scorers, matching: _key('hof-podium-base-$rank')),
        findsOneWidget,
      );
    }
    // Op de eerste plek de voornaam; de klassieke medaillerij is er niet.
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

    // In de nieuwe stijl staan de tablabels in hoofdletters.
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
        of: _key('hof-badge-14-hattrick_hero'),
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
