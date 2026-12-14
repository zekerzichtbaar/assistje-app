import 'dart:math' as math;

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'poule_fixtures.dart';

const _poule = 'GET /teams/3/poule';

/// Start ingelogd in een team met poule en opent `/poule`.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  required void Function(FakeHttpAdapter http) setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [ApiFixtures.membership(hasPoule: true)],
    setup: setup,
  );
  container.read(routerProvider).go(AppRoutes.poule);
  await pumpUntilFound(tester, find.byKey(const ValueKey('poule-screen')));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder _key(String key) => find.byKey(ValueKey(key));

BoxDecoration? _decoration(WidgetTester tester, Finder finder) =>
    tester.widget<Container>(finder).decoration as BoxDecoration?;

/// De hoek van een [Transform.rotate], in graden.
double _degrees(WidgetTester tester, Finder finder) {
  final m = tester.widget<Transform>(finder).transform;
  return math.atan2(m.entry(1, 0), m.entry(0, 0)) * 180 / math.pi;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('stand, uitslagen en programma', (tester) async {
    final (container, _) = await _open(
      tester,
      setup: (http) => http.on(_poule, 200, PouleFixtures.poule()),
    );

    expect(currentTitle(tester), 'Poule');
    expect(find.text('2e klasse H · Mannen zaterdag reserve'), findsOneWidget);
    expect(find.byKey(const ValueKey('poule-updated')), findsOneWidget);
    expect(find.byKey(const ValueKey('poule-standing-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('poule-standing-2')), findsOneWidget);
    expect(find.text('-2'), findsOneWidget);
    expect(find.text('+10'), findsOneWidget);

    await _tap(tester, find.text('UITSLAGEN'));
    expect(find.byKey(const ValueKey('poule-result-0-0')), findsOneWidget);
    // De uitslag als scorebordje: twee tegels.
    final result = find.byKey(const ValueKey('poule-result-0-0'));
    expect(
      find.descendant(of: result, matching: find.text('1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: result, matching: find.text('3')),
      findsOneWidget,
    );
    expect(find.text("Roda '46 3"), findsOneWidget);

    await _tap(tester, find.text('PROGRAMMA'));
    expect(find.byKey(const ValueKey('poule-fixture-0-0')), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);
    expect(find.text('SVL 2'), findsOneWidget);

    // Eigen uitslag met event → activiteit.
    await _tap(tester, find.text('UITSLAGEN'));
    await _tap(tester, find.byKey(const ValueKey('poule-result-0-0')));
    expect(container.read(routerProvider).state.uri.path, '/events/812');
  });

  testWidgets(
    'programma: standaardstatus "Te spelen" verborgen, afwijking niet',
    (tester) async {
      await _open(
        tester,
        setup: (http) => http.on(
          _poule,
          200,
          PouleFixtures.poule(
            fixtures: [
              {
                'date': '2026-10-17',
                'matches': [
                  {
                    ...PouleFixtures.fixture(),
                    'home': 'Hooglanderveen 2',
                    'status': 'Te spelen',
                  },
                  {
                    ...PouleFixtures.fixture(),
                    'time': '14:30',
                    'status': 'Afgelast',
                  },
                ],
              },
            ],
          ),
        ),
      );

      await _tap(tester, find.text('PROGRAMMA'));
      // Te lang voor één regel: ingekort, maar het teamnummer blijft en de
      // schermlezer hoort de hele naam.
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Hooglanderveen 2',
        ),
        findsWidgets,
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              (w.data ?? '') != 'Hooglanderveen 2' &&
              (w.data ?? '').startsWith('Hoog') &&
              (w.data ?? '').endsWith('… 2'),
        ),
        findsOneWidget,
      );
      expect(find.text('Te spelen'), findsNothing);
      expect(find.text('Afgelast'), findsOneWidget);
    },
  );

  testWidgets('geen poulecode (404) → lege staat', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(_poule, 404, {'message': 'Not found.'}),
    );
    expect(find.byKey(const ValueKey('poule-none')), findsOneWidget);
    expect(find.text('Geen poule gekoppeld'), findsOneWidget);
  });

  testWidgets('nog nooit gesynct → uitleg', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(_poule, 200, PouleFixtures.neverSynced()),
    );
    expect(find.byKey(const ValueKey('poule-not-synced')), findsOneWidget);
    expect(find.byKey(const ValueKey('poule-tabs')), findsNothing);
  });

  testWidgets('lege uitslagen per tab', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(
        _poule,
        200,
        PouleFixtures.poule(results: const [], fixtures: const []),
      ),
    );
    await _tap(tester, find.text('UITSLAGEN'));
    expect(find.byKey(const ValueKey('poule-results-empty')), findsOneWidget);
    await _tap(tester, find.text('PROGRAMMA'));
    expect(find.byKey(const ValueKey('poule-fixtures-empty')), findsOneWidget);
  });

  testWidgets('laadfout → opnieuw proberen', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(_poule, 500, {'message': 'Kapot.'}),
    );
    expect(find.byKey(const ValueKey('poule-error')), findsOneWidget);
    expect(find.text('Kapot.'), findsOneWidget);

    http.on(_poule, 200, PouleFixtures.poule());
    await _tap(tester, find.byKey(const ValueKey('poule-retry')));
    expect(find.byKey(const ValueKey('poule-standing-1')), findsOneWidget);
  });

  group('bord Poule (licht)', () {
    testWidgets('kop via ScreenHeader, ondertitel en "Bijgewerkt" in cond', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) => http.on(_poule, 200, PouleFixtures.poule()),
      );

      final header = find.byType(ScreenHeader);
      expect(header, findsOneWidget);
      expect(
        find.descendant(
          of: header,
          matching: find.byKey(const Key('placeholder-title')),
        ),
        findsOneWidget,
      );
      expect(tester.widget<MarkedTitle>(find.byType(MarkedTitle)).fontSize, 34);

      final subtitle = tester.widget<Text>(_key('poule-subtitle'));
      expect(subtitle.style!.fontSize, 15);
      expect(subtitle.style!.fontWeight, FontWeight.w600);

      final updated = tester.widget<Text>(_key('poule-updated'));
      expect(updated.data, startsWith('BIJGEWERKT '));
      expect(updated.data, updated.data!.toUpperCase());
      expect(updated.style!.fontFamily, 'ArchivoNarrow');
      expect(updated.style!.fontSize, 12);

      // 18 van de kant, zoals het bord; de stand 14 onder de segmenten.
      final card = tester.getRect(_key('poule-standing'));
      expect(card.left, tester.getTopLeft(header).dx);
      expect(
        card.top - tester.getRect(_key('poule-tabs')).bottom,
        moreOrLessEquals(14),
      );
    });

    testWidgets(
      'stand als sticker: stippellijnen, onze rij geel met schaduw 2, '
      'Koploper +4°, logo 30 met inkrand',
      (tester) async {
        await _open(
          tester,
          setup: (http) => http.on(
            _poule,
            200,
            PouleFixtures.poule(
              standing: [
                PouleFixtures.standing(),
                PouleFixtures.standing(
                  position: 2,
                  team: 'SVL 2',
                  own: false,
                  logo: null,
                ),
                PouleFixtures.standing(
                  position: 3,
                  team: 'VVZA 2',
                  own: false,
                  logo: null,
                ),
              ],
            ),
          ),
        );

        final card = tester.widget<AppCard>(_key('poule-standing'));
        expect(card.lifted, isTrue);
        expect(card.padding, const EdgeInsets.fromLTRB(0, 4, 0, 6));
        // Geen streep boven of onder onze rij (die heeft een rand), wel
        // tussen de andere ploegen.
        expect(
          find.descendant(
            of: _key('poule-standing'),
            matching: _key('sticker-divider'),
          ),
          findsOneWidget,
        );

        final own = _decoration(tester, _key('poule-standing-1'))!;
        expect(own.color, AssistjeDesign.sun);
        expect(own.borderRadius, BorderRadius.circular(12));
        expect((own.border! as Border).top.color, AssistjeDesign.ink);
        expect(own.boxShadow!.single.offset, const Offset(2, 2));
        // 50 binnen de rand, plus de marge van 2 boven en onder.
        expect(
          tester.getSize(_key('poule-standing-1')).height,
          50 + 2 * AssistjeDesign.stickerBorder + 2 * 2,
        );
        expect(_decoration(tester, _key('poule-standing-2')), isNull);
        expect(tester.getSize(_key('poule-standing-2')).height, 48);

        // Koploper: +4°, rechtsboven over de rand van onze rij.
        expect(find.text('KOPLOPER'), findsOneWidget);
        expect(_degrees(tester, _key('poule-leader')), moreOrLessEquals(4));
        final tag = tester.getRect(_key('poule-leader'));
        // De rij met marge (6 opzij, 2 boven): het labeltje steekt 6 voorbij
        // de rand van de sticker en 12 erboven uit.
        final row = tester.getRect(_key('poule-standing-1'));
        expect(tag.top, lessThan(row.top + 2));
        expect(tag.right, greaterThan(row.right - 6));
        expect(
          find.bySemanticsLabel(RegExp('Valleivogels 3.*Koploper')),
          findsOneWidget,
        );

        // Een ploeg zonder logo: wit rondje van 30 met inkrand, initialen
        // in Archivo Black.
        final logo = find.descendant(
          of: _key('poule-standing-2'),
          matching: _key('poule-logo'),
        );
        expect(tester.getSize(logo), const Size.square(30));
        final ring = _decoration(tester, logo)!;
        expect(ring.color, Colors.white);
        expect(
          (ring.border! as Border).top.width,
          AssistjeDesign.stickerBorder,
        );
        expect((ring.border! as Border).top.color, AssistjeDesign.ink);
        final initials = tester.widget<Text>(
          find.descendant(of: logo, matching: find.text('S2')),
        );
        expect(initials.style!.fontFamily, 'ArchivoBlack');
        expect(initials.style!.color, AssistjeDesign.ink);
      },
    );

    testWidgets('niet eerste: geen Koploper; zonder logo wij in de clubkleur', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) => http.on(
          _poule,
          200,
          PouleFixtures.poule(
            standing: [
              PouleFixtures.standing(
                team: 'SVL 2',
                own: false,
                logo: null,
                points: 15,
              ),
              PouleFixtures.standing(position: 2, logo: null),
            ],
          ),
        ),
      );

      expect(_key('poule-leader'), findsNothing);
      expect(find.text('KOPLOPER'), findsNothing);
      expect(
        _decoration(tester, _key('poule-standing-2'))!.color,
        AssistjeDesign.sun,
      );
      final t = AssistjeTokens.of(tester.element(_key('poule-standing-2')));
      final initials = find.descendant(
        of: _key('poule-standing-2'),
        matching: _key('poule-logo-initials'),
      );
      expect(_decoration(tester, initials)!.color, t.primary);
      expect(
        tester
            .widget<Text>(
              find.descendant(of: initials, matching: find.text('V3')),
            )
            .style!
            .color,
        t.primaryContrast,
      );
    });

    testWidgets('uitslagen: dagkop, onze wedstrijd zon-geel, verlies roze', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        setup: (http) => http.on(
          _poule,
          200,
          PouleFixtures.poule(
            results: [
              {
                'date': '2026-10-03',
                'matches': [
                  {...PouleFixtures.result(), 'score': '3-1'},
                  {...PouleFixtures.fixture(), 'score': '2-2'},
                ],
              },
            ],
          ),
        ),
      );
      await _tap(tester, find.text('UITSLAGEN'));

      expect(find.byType(DayHeader), findsOneWidget);
      expect(
        find.descendant(
          of: _key('day-header-number'),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );

      final ours = find.descendant(
        of: _key('poule-result-0-0'),
        matching: _key('poule-match-ours'),
      );
      expect(ours, findsOneWidget);
      final lift =
          tester.widget<DecoratedBox>(ours).decoration as BoxDecoration;
      expect(lift.boxShadow!.single.offset, const Offset(2, 2));
      expect(
        tester
            .widget<Material>(
              find.descendant(of: ours, matching: find.byType(Material)).first,
            )
            .color,
        AssistjeDesign.sun,
      );
      expect(
        find.descendant(
          of: _key('poule-result-0-1'),
          matching: _key('poule-match-ours'),
        ),
        findsNothing,
      );

      // Verloren: twee roze tegels, nergens rood.
      Finder tiles(Color color) => find.descendant(
        of: _key('poule-result-0-0'),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              (w.decoration as BoxDecoration?)?.color == color,
        ),
      );
      expect(tiles(AssistjeDesign.chosenAbsent), findsNWidgets(2));
      expect(tiles(StatusColors.red200), findsNothing);

      // Tikken op onze uitslag opent nog steeds de activiteit.
      await _tap(tester, ours);
      expect(container.read(routerProvider).state.uri.path, '/events/812');
    });

    testWidgets('donker houdt de oude vorm', (tester) async {
      final (container, _) = await _open(
        tester,
        setup: (http) => http.on(_poule, 200, PouleFixtures.poule()),
      );
      await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      await tester.pumpAndSettle();

      expect(find.byType(ScreenHeader), findsNothing);
      expect(currentTitle(tester), 'Poule');
      expect(
        tester
            .widget<Text>(find.byKey(const Key('placeholder-title')))
            .style!
            .fontSize,
        28,
      );
      expect(_key('poule-leader'), findsNothing);
      expect(_key('poule-logo'), findsNothing);
      expect(
        _decoration(tester, _key('poule-standing-1'))!.color,
        AssistjeDesign.grassDark,
      );

      await _tap(tester, find.text('UITSLAGEN'));
      expect(find.byType(DayHeader), findsNothing);
      expect(_key('poule-match-ours'), findsNothing);

      await container.read(themeModeProvider.notifier).set(ThemeMode.light);
      await tester.pumpAndSettle();
    });
  });
}
