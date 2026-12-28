import 'dart:math' as math;

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/stats/presentation/widgets/stats_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'stats_fixtures.dart';

Finder _glyph(GlyphName name) =>
    find.byWidgetPredicate((w) => w is Glyph && w.name == name);

Finder _key(String key) => find.byKey(ValueKey(key));

/// Opent `/stats` met Sam (14, ik) en Joris (22); [sport] standaard voetbal.
Future<ProviderContainer> _open(
  WidgetTester tester, {
  Map<String, dynamic>? sport,
  Map<String, dynamic>? data,
  Map<String, dynamic>? hallOfFame,
}) async {
  final (container, _) = await pumpSignedIn(
    tester,
    teams: [
      {
        ...ApiFixtures.membership(features: {'stats': true}),
        'sport': sport ?? StatsFixtures.footballSport(),
      },
    ],
    setup: (http) {
      http.on('GET /teams/3/stats', 200, StatsFixtures.response(data));
      if (hallOfFame != null) {
        http.on('GET /teams/3/hall-of-fame', 200, {'data': hallOfFame});
      }
    },
  );
  container.read(routerProvider).go(AppRoutes.stats);
  await pumpUntilFound(tester, find.byKey(const ValueKey('stats-screen')));
  await tester.pumpAndSettle();
  return container;
}

/// Speelminuten zonder doelpunten of vlag: één cijfer, zoals op het bord.
Map<String, dynamic> _minutesOnlySport() => {
  ...StatsFixtures.footballSport(),
  'tracks_scorers': false,
  'supports_flag_duty': false,
};

BoxDecoration _decoration(WidgetTester tester, Finder container) =>
    tester.widget<Container>(container).decoration! as BoxDecoration;

/// Statistieken als `TeamStats.tsx`: getekende iconen bij
/// de aanwezigheidsbalken en `TitleIcon` in de titelchips.
void main() {
  testWidgets('spelerskaart: titels met TitleIcon', (tester) async {
    await _open(
      tester,
      data: {
        'rows': [
          StatsFixtures.samRow({
            'titles': [
              {'key': 'topscorer', 'icon': '⚽', 'label': 'Topscorer'},
              {'key': 'onbekend', 'icon': '🦄', 'label': 'Eenhoorn'},
            ],
          }),
          StatsFixtures.joriRow(),
        ],
      },
    );

    // Titel met tekening: de kroon; zonder: de emoji van de server.
    expect(
      find.descendant(
        of: _key('stats-title-topscorer'),
        matching: _glyph(GlyphName.crown),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Topscorer'), findsOneWidget);
    expect(find.text('⚽ Topscorer'), findsNothing);
    expect(
      find.descendant(
        of: _key('stats-title-onbekend'),
        matching: find.byType(TitleIcon),
      ),
      findsOneWidget,
    );
    expect(find.text('🦄'), findsOneWidget);
  });

  group('bord Stats (licht)', () {
    testWidgets('titel via ScreenHeader, export als icoonknop', (tester) async {
      await _open(tester);

      expect(currentTitle(tester), 'Statistieken');
      final header = find.ancestor(
        of: find.byKey(const Key('placeholder-title')),
        matching: find.byType(ScreenHeader),
      );
      expect(header, findsOneWidget);
      expect(find.byType(StatsScreenTitle), findsNothing);
      expect(
        find.descendant(of: header, matching: _key('stats-export')),
        findsOneWidget,
      );
    });

    testWidgets('filterknoppen: witte stickers in één rij, ≥ 44 tikvlak', (
      tester,
    ) async {
      await _open(tester);

      final chips = find.descendant(
        of: _key('stats-filters'),
        matching: _key('app-option-picker-chip'),
      );
      // Seizoen, periode, weergave.
      expect(chips, findsNWidgets(3));
      expect(find.text('2026/2027'), findsOneWidget);
      expect(find.text('Heel seizoen'), findsOneWidget);
      // De sorteerknop zegt zichtbaar wat hij doet (en VoiceOver hetzelfde).
      expect(find.text('Sorteren: Overzicht'), findsOneWidget);
      expect(find.text('Overzicht'), findsNothing);
      expect(
        find.descendant(
          of: _key('stats-sort-picker'),
          matching: find.text('Sorteren: Overzicht'),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Sorteren: Overzicht'), findsOneWidget);

      final chip = chips.first;
      final box =
          tester.widget<AnimatedContainer>(chip).decoration! as BoxDecoration;
      expect(box.color, Colors.white);
      expect((box.border! as Border).top.width, AssistjeDesign.stickerBorder);
      expect((box.border! as Border).top.color, AssistjeDesign.ink);
      expect(box.borderRadius, BorderRadius.circular(12));
      expect(box.boxShadow!.single.offset, const Offset(0, 1));
      expect(tester.getSize(chip).height, 40);
      expect(tester.getSize(_key('stats-window')).height, 44);

      // Naast elkaar, op dezelfde hoogte.
      final season = tester.getTopLeft(_key('stats-season-picker'));
      final scope = tester.getTopLeft(_key('stats-window'));
      expect(scope.dy, season.dy);
      expect(scope.dx, greaterThan(season.dx));
    });

    testWidgets('spelerskaart als sticker; jouw kaart geel met scheve Jij', (
      tester,
    ) async {
      await _open(tester);

      final joris = tester.widget<AppCard>(_key('stats-row-22'));
      expect(joris.tint, isNull);
      expect(joris.onTap, isNotNull);
      expect(
        joris.padding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      );

      final sam = tester.widget<AppCard>(_key('stats-row-14'));
      expect(sam.tint, AssistjeDesign.sun);
      // Een sticker: inkrand, geel vlak.
      final material = tester.widget<Material>(
        find
            .descendant(
              of: _key('stats-row-14'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.color, AssistjeDesign.sun);
      expect(
        (material.shape! as RoundedRectangleBorder).side.color,
        AssistjeDesign.ink,
      );

      final you = tester.widget<YouTag>(_key('stats-me-badge'));
      expect(you.fill, Colors.white);
      expect(you.tilt, -3);
      final rotate = tester.widget<Transform>(
        find.descendant(
          of: _key('stats-me-badge'),
          matching: find.byType(Transform),
        ),
      );
      expect(
        rotate.transform.getRotation().entry(1, 0),
        closeTo(math.sin(-3 * math.pi / 180), 1e-6),
      );

      // Avatar 46 met inkrand, initialen op wit, net als overal (R9).
      final avatar = tester.widget<AppAvatar>(_key('stats-avatar-14'));
      expect(avatar.size, 46);
      expect(avatar.background, isNull);
      expect(
        tester.widget<AppAvatar>(_key('stats-avatar-22')).background,
        isNull,
      );
      expect(avatar.shirtNumber, 7);
    });

    testWidgets('opkomstbalken: 14 hoog, inkrand, soortkleur', (tester) async {
      await _open(tester);

      StickerBar bar(int player, String kind) => tester.widget<StickerBar>(
        find.descendant(
          of: _key('stats-row-$player'),
          matching: _key('stats-bar-$kind'),
        ),
      );
      final match = bar(14, 'match');
      expect(match.height, 14);
      expect(match.edge, isNull); // inkt
      expect(match.parts.single.$1, closeTo(0.875, 1e-9));
      expect(match.parts.single.$2, AssistjeDesign.grass);
      expect(bar(14, 'training').parts.single.$2, AssistjeDesign.lilac);
      // Joris: 50% van de wedstrijden, onder de 60: perzik.
      expect(bar(22, 'match').parts.single.$2, AssistjeDesign.peach);
      expect(find.text('WEDSTR.'), findsNWidgets(2));
      expect(find.text('88%'), findsOneWidget);
      // Geen tekeningen bij de balken (bord).
      expect(_glyph(GlyphName.trophy), findsNothing);
    });

    testWidgets('minuten: groot cijfer onder een stippellijn', (tester) async {
      await _open(tester, sport: _minutesOnlySport());

      final figures = _key('stats-tile-minutes-14');
      expect(
        find.descendant(of: _key('stats-row-14'), matching: figures),
        findsOneWidget,
      );
      final number = tester.widget<Text>(
        find.descendant(of: figures, matching: find.text('610')),
      );
      expect(number.style!.fontFamily, 'ArchivoBlack');
      expect(number.style!.fontSize, 28);
      expect(find.text('MINUTEN · 8 WEDSTRIJDEN'), findsOneWidget);
      expect(
        find.descendant(
          of: _key('stats-row-14'),
          matching: find.byType(StickerDivider),
        ),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(figures).dy,
        greaterThan(
          tester
              .getTopLeft(
                find
                    .descendant(
                      of: _key('stats-row-14'),
                      matching: find.byType(StickerDivider),
                    )
                    .first,
              )
              .dy,
        ),
      );
    });

    testWidgets('meer cijfers naast elkaar, label eronder', (tester) async {
      await _open(tester);

      final goals = _key('stats-tile-goals-14');
      final minutes = _key('stats-tile-minutes-14');
      expect(tester.getTopLeft(goals).dy, tester.getTopLeft(minutes).dy);
      expect(
        tester.getTopLeft(minutes).dx,
        greaterThan(tester.getTopLeft(goals).dx),
      );
      expect(
        tester
            .widget<Text>(
              find.descendant(of: minutes, matching: find.text('610')),
            )
            .style!
            .fontSize,
        28,
      );
      expect(find.text('MIN · 8 W.'), findsOneWidget);
    });

    testWidgets('vorm: stickertjes, afwezig roze', (tester) async {
      await _open(
        tester,
        data: {
          'rows': [
            {
              'player_id': 14,
              'name': 'Sam',
              'recent_form': [
                {'event_id': 1, 'type': 'match', 'status': 'present'},
                {'event_id': 2, 'type': 'training', 'status': 'absent'},
              ],
            },
          ],
        },
      );
      final dots = find.descendant(
        of: _key('stats-form-14'),
        matching: find.byType(Container),
      );
      expect(_decoration(tester, dots.first).color, AssistjeDesign.grass);
      expect(_decoration(tester, dots.last).color, AssistjeDesign.chosenAbsent);
      expect(
        (_decoration(tester, dots.last).border! as Border).top.color,
        AssistjeDesign.ink,
      );
    });
  });

  test('soortkleur opkomst: training lila, wedstrijd groen, < 60 perzik', () {
    expect(attendanceKindColor(30, training: true), AssistjeDesign.lilac);
    expect(attendanceKindColor(88, training: false), AssistjeDesign.grass);
    expect(attendanceKindColor(60, training: false), AssistjeDesign.grass);
    expect(attendanceKindColor(59, training: false), AssistjeDesign.peach);
  });

  testWidgets('a tap on a title explains it, with everyone who has it', (
    tester,
  ) async {
    await _open(
      tester,
      data: {
        'rows': [
          StatsFixtures.samRow({
            'position': 'CM',
            'titles': [
              {'key': 'topscorer', 'icon': '⚽', 'label': 'Topscorer'},
            ],
          }),
          StatsFixtures.joriRow(),
        ],
      },
      hallOfFame: {
        'titles': [
          {
            'key': 'topscorer',
            'label': 'Topscorer',
            'icon': '⚽',
            'value': '4',
            'caption': 'goals',
            'holders': [
              {'player_id': 14, 'name': 'Sam'},
              {'player_id': 22, 'name': 'Joris'},
            ],
          },
        ],
      },
    );

    await tester.tap(_key('stats-title-topscorer'));
    await tester.pumpAndSettle();

    expect(_key('hof-explanation'), findsOneWidget);
    expect(_key('hof-holder-14'), findsOneWidget);
    expect(_key('hof-holder-22'), findsOneWidget);
    expect(find.text('4 goals'), findsNWidgets(2));
  });

  testWidgets('without internet the title still names its player', (
    tester,
  ) async {
    await _open(
      tester,
      data: {
        'rows': [
          StatsFixtures.samRow({
            'titles': [
              {'key': 'topscorer', 'icon': '⚽', 'label': 'Topscorer'},
            ],
          }),
        ],
      },
    );
    await tester.tap(_key('stats-title-topscorer'));
    await tester.pumpAndSettle();
    expect(_key('hof-explanation'), findsOneWidget);
    expect(_key('hof-holder-14'), findsOneWidget);
  });

  testWidgets('no medal for zero, and the dots are explained', (tester) async {
    await _open(
      tester,
      data: {
        'rows': [
          StatsFixtures.samRow({
            'goals': 2,
            'recent_form': [
              {'event_id': 1, 'type': 'match', 'status': 'present'},
            ],
          }),
          {...StatsFixtures.joriRow(), 'goals': 0},
        ],
      },
    );
    expect(_key('stats-form-legend'), findsOneWidget);

    await tester.tap(_key('stats-sort-picker'));
    await tester.pumpAndSettle();
    await tester.tap(_key('stats-sort-goals'));
    await tester.pumpAndSettle();
    expect(find.text('🥇'), findsOneWidget);
    expect(find.text('🥈'), findsNothing);
    // The legend goes with the dots.
    expect(_key('stats-form-legend'), findsNothing);
  });
}
