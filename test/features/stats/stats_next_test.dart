import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/glyph.dart';
import 'package:assistje/features/stats/presentation/widgets/title_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'stats_fixtures.dart';

Finder _glyph(GlyphName name) =>
    find.byWidgetPredicate((w) => w is Glyph && w.name == name);

/// Statistieken in de nieuwe stijl (`TeamStats.tsx`): getekende iconen bij
/// de aanwezigheidsbalken en `TitleIcon` in de titelchips.
void main() {
  testWidgets('spelerskaart: trofee en tactiekbord, titels met TitleIcon', (
    tester,
  ) async {
    final (container, _) = await pumpSignedIn(
      tester,
      design: AppDesign.next,
      teams: [
        {
          ...ApiFixtures.membership(features: {'stats': true}),
          'sport': StatsFixtures.footballSport(),
        },
      ],
      setup: (http) => http.on(
        'GET /teams/3/stats',
        200,
        StatsFixtures.response({
          'rows': [
            StatsFixtures.samRow({
              'titles': [
                {'key': 'topscorer', 'icon': '⚽', 'label': 'Topscorer'},
                {'key': 'onbekend', 'icon': '🦄', 'label': 'Eenhoorn'},
              ],
            }),
            StatsFixtures.joriRow(),
          ],
        }),
      ),
    );
    container.read(routerProvider).go(AppRoutes.stats);
    await pumpUntilFound(tester, find.byKey(const ValueKey('stats-screen')));
    await tester.pumpAndSettle();

    final sam = find.byKey(const ValueKey('stats-row-14'));
    expect(
      find.descendant(of: sam, matching: _glyph(GlyphName.trophy)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sam, matching: _glyph(GlyphName.tactics)),
      findsOneWidget,
    );

    // Titel met tekening: de kroon; zonder: de emoji van de server.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('stats-title-topscorer')),
        matching: _glyph(GlyphName.crown),
      ),
      findsOneWidget,
    );
    expect(find.text('Topscorer'), findsOneWidget);
    expect(find.text('⚽ Topscorer'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('stats-title-onbekend')),
        matching: find.byType(TitleIcon),
      ),
      findsOneWidget,
    );
    expect(find.text('🦄'), findsOneWidget);
  });
}
