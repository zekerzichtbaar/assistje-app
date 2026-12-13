import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/shell.dart';
import '../team/board_test_helpers.dart';
import 'report_fixtures.dart';

// Het wedstrijdverslag (`/events/:id/report`) en zijn vier sheets in licht
// als stickers: geen eigen bord, wel de zes regels van het stickervel
// (`ontwerp/Main.dc.html`). Donker blijft zoals het was.

/// Start ingelogd als trainer en opent het verslag; met [size] op dat
/// toestel (3×), met [textScale] grote tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? data,
  Map<String, dynamic>? flag,
  bool dark = false,
  Size? size,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [ReportFixtures.membership()],
    setup: (http) {
      http
        ..on(
          ReportFixtures.get,
          200,
          ReportFixtures.wrap(data ?? ReportFixtures.setsData()),
        )
        ..on(
          ReportFixtures.eventGet,
          200,
          ReportFixtures.eventDetail(flag: flag),
        );
      setup?.call(http);
    },
  );
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  if (size != null) {
    tester.view
      ..physicalSize = size * 3
      ..padding = const FakeViewPadding(top: 20 * 3)
      ..viewPadding = const FakeViewPadding(top: 20 * 3);
  }
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  await tester.pumpAndSettle();
  unawaited(container.read(routerProvider).push('/events/412/report'));
  await tester.pumpAndSettle();
  expect(byKey('report-screen'), findsOneWidget);
  return (container, backend.http);
}

Finder get _screen => byKey('report-screen');

Finder get _scrollable => inside(_screen, find.byType(Scrollable)).first;

Finder get _sheet => find.byType(AppSheet);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _closeSheet(WidgetTester tester) async {
  Navigator.of(tester.element(_sheet)).pop();
  await tester.pumpAndSettle();
}

/// De inkrand van de (eerste) [AppCard] in of op [of].
void _expectCardInk(WidgetTester tester, Finder of) {
  final card = find
      .descendant(of: of, matching: find.byType(AppCard), matchRoot: true)
      .first;
  final material = tester.widget<Material>(
    inside(card, find.byType(Material)).first,
  );
  final side = (material.shape! as RoundedRectangleBorder).side;
  expect(side.color, AssistjeDesign.ink);
  expect(side.width, AssistjeDesign.stickerBorder);
}

/// Het vlak van de eerste knop (`AnimatedContainer` met schaduw) in [of].
BoxDecoration _buttonFace(WidgetTester tester, Finder of) => tester
    .widgetList<AnimatedContainer>(inside(of, find.byType(AnimatedContainer)))
    .map((c) => c.decoration)
    .whereType<BoxDecoration>()
    .firstWhere((d) => d.border != null);

/// Het vlak van een [EventChoiceSticker] onder [of].
BoxDecoration _stickerFace(WidgetTester tester, Finder of) =>
    tester
            .widget<AnimatedContainer>(
              find
                  .descendant(
                    of: of,
                    matching: byKey('event-choice-face'),
                    matchRoot: true,
                  )
                  .first,
            )
            .decoration!
        as BoxDecoration;

/// Alle draaiingen (≠ 0) onder [of].
List<Transform> _tilts(WidgetTester tester, Finder of) => [
  for (final t in tester.widgetList<Transform>(
    inside(of, find.byType(Transform)),
  ))
    if (t.transform.storage[1].abs() > 1e-6) t,
];

int _daans([Finder? within]) => within == null
    ? find.byType(DaanBubble).evaluate().length
    : inside(within, find.byType(DaanBubble)).evaluate().length;

TextStyle _style(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text).last).style!;

void _expectBoardLabel(WidgetTester tester, String text) {
  final style = _style(tester, text);
  expectCond(style);
  expect(style.color, AssistjeDesign.ink, reason: text);
}

void _expectSave52(WidgetTester tester, String key) {
  expect(tester.widget(byKey(key)), isA<SettingsSaveButton>());
  expect(tester.getSize(byKey(key)).height, 52);
}

Future<void> _openScout(WidgetTester tester) async {
  await _tap(tester, byKey('report-import'));
  await tester.enterText(byKey('report-scout-text'), 'Nr Naam Ptn\n4 Ilse 14');
  await tester.pump();
  await _tap(tester, byKey('report-scout-read'));
}

void _scoutRoute(FakeHttpAdapter http) =>
    http.on(ReportFixtures.scout, 200, ReportFixtures.scoutPreview());

void main() {
  setUpAll(loadBoardFonts);

  group('verslag (licht)', () {
    testWidgets('18 van de kant, 14 ertussen; informatie plat, het blad '
        '(tikbare rijen) met schaduw 4, knoppen schaduw 3', (tester) async {
      await _open(tester, flag: ReportFixtures.flag());
      final width = tester.getSize(_screen).width;
      final score = tester.getRect(byKey('report-score-card'));
      final flag = tester.getRect(byKey('report-flag-card'));
      final stats = tester.getRect(byKey('report-stats-card'));
      final match = tester.getRect(byKey('report-match'));
      expect(score.left, 18);
      expect(score.right, moreOrLessEquals(width - 18));
      expect(match.left, 18);
      expect(score.top - match.bottom, moreOrLessEquals(14));
      expect(flag.top - score.bottom, moreOrLessEquals(14));
      final head = tester.getRect(byKey('report-stats-head'));
      expect(head.top - flag.bottom, moreOrLessEquals(14));
      expect(stats.top - head.bottom, moreOrLessEquals(10));
      expect(stats.left, 18);

      // Regel 2: uitslag en vlaggers informeren (rand, geen schaduw); het
      // blad opent per rij een sheet (schaduw).
      expect(cardShadow(tester, byKey('report-score-card')), isEmpty);
      _expectCardInk(tester, byKey('report-score-card'));
      expect(cardShadow(tester, byKey('report-flag-card')), isEmpty);
      _expectCardInk(tester, byKey('report-flag-card'));
      expectLift(cardShadow(tester, byKey('report-stats-card')), 4);
      _expectCardInk(tester, byKey('report-stats-card'));

      for (final key in [
        'report-edit-score',
        'report-edit-flag',
        'report-import',
      ]) {
        final face = _buttonFace(tester, byKey(key));
        expectLift(face.boxShadow, 3);
        expectInkBorder(face.border);
      }
      // Rijen gescheiden door stippellijnen, niet door haarlijnen.
      expect(
        inside(byKey('report-stats-card'), find.byType(StickerDivider)),
        findsWidgets,
      );
      expect(
        inside(byKey('report-stats-card'), find.byType(Divider)),
        findsNothing,
      );
    });

    testWidgets('de kop van het blad in cond op de grond, Importeren '
        'ernaast; de kaart bevat alleen de spelers', (tester) async {
      await _open(tester);
      final head = _style(tester, 'PER SPELER, NA AFLOOP');
      expectCond(head);
      expect(head.fontSize, 14);
      expect(head.color, AssistjeDesign.ink);
      expect(
        inside(byKey('report-stats-card'), find.text('PER SPELER, NA AFLOOP')),
        findsNothing,
      );
      expect(
        inside(byKey('report-stats-card'), byKey('report-import')),
        findsNothing,
      );
      expect(
        tester.getRect(byKey('report-stats-card')).top -
            tester.getRect(byKey('report-stats-head')).bottom,
        moreOrLessEquals(10),
      );
      // Het midden van de kaart is een spelersrij (tikbaar).
      final center = tester.getCenter(byKey('report-stats-card'));
      final row = tester.getRect(byKey('report-player-37'));
      expect(row.contains(center), isTrue);
    });

    testWidgets('zonder opstelling: een paneel met inkrand zonder schaduw', (
      tester,
    ) async {
      await _open(tester, data: ReportFixtures.setsData(withLineup: false));
      final panel = tester.widget<Container>(byKey('report-no-lineup'));
      final face = panel.decoration! as BoxDecoration;
      expectInkBorder(face.border);
      expect(face.boxShadow, isNull);
      expect(
        tester.getRect(byKey('report-stats-head')).top -
            tester.getRect(byKey('report-no-lineup')).bottom,
        moreOrLessEquals(14),
      );
    });

    testWidgets('één ding scheef: de score, Archivo Black, krimpt in een '
        'FittedBox, gras bij winst', (tester) async {
      await _open(tester);
      // Binnen de lijst (de FAB-overgang van de Scaffold telt niet).
      final tilts = _tilts(tester, _scrollable);
      expect(tilts, hasLength(1));
      expect(tester.widget(byKey('report-score-tilt')), same(tilts.single));
      final angle = tilts.single.transform.storage;
      // -2°: sin(-2°) ≈ -0,0349.
      expect(angle[1], moreOrLessEquals(-0.0349, epsilon: 0.001));

      final score = tester.widget<Text>(byKey('report-score'));
      expect(score.data, '1 - 3');
      expect(score.style!.fontFamily, 'ArchivoBlack');
      expect(
        find.ancestor(
          of: byKey('report-score'),
          matching: find.byType(FittedBox),
        ),
        findsWidgets,
      );
      // Wij spelen uit: 1 - 3 is gewonnen.
      final tile = tester.widget<Container>(byKey('report-score-tile'));
      final face = tile.decoration! as BoxDecoration;
      expect(face.color, AssistjeDesign.grass);
      expectInkBorder(face.border);

      // Setstanden als labels (rand, geen schaduw, cijfers in Archivo
      // Black): verloren roze (nooit rood), gewonnen gras.
      BoxDecoration set(int n) =>
          tester
                  .widget<Container>(
                    find
                        .descendant(
                          of: byKey('report-set-$n'),
                          matching: find.byType(Container),
                          matchRoot: true,
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(set(1).color, AssistjeDesign.chosenAbsent);
      expect(set(2).color, AssistjeDesign.grass);
      expectInkBorder(set(1).border);
      expect(set(1).boxShadow, isNull);
      expect(_style(tester, '25-21').fontFamily, 'ArchivoBlack');
    });

    testWidgets('verlies: de scoretegel roze, nooit rood', (tester) async {
      await _open(tester, data: ReportFixtures.setsData(home: 3, away: 1));
      final tile = tester.widget<Container>(byKey('report-score-tile'));
      expect(
        (tile.decoration! as BoxDecoration).color,
        AssistjeDesign.chosenAbsent,
      );
    });

    testWidgets('labels in cond; cijfers in het blad in Archivo Black', (
      tester,
    ) async {
      await _open(tester, flag: ReportFixtures.flag());
      for (final text in ['UITSLAG', 'VLAGGEN', 'SPELER']) {
        _expectBoardLabel(tester, text);
      }
      final value = tester.widget<Text>(byKey('report-value-37-points'));
      expect(value.style!.fontFamily, 'ArchivoBlack');
      expect(
        find.ancestor(
          of: byKey('report-value-37-points'),
          matching: find.byType(FittedBox),
        ),
        findsOneWidget,
      );
    });

    testWidgets('kleurensweep: geen rood, amber, smaragd of grijze lijnen', (
      tester,
    ) async {
      await _open(
        tester,
        data: ReportFixtures.setsData(withLineup: false),
        flag: ReportFixtures.flag(),
      );
      await walkScreen(
        tester,
        _scrollable,
        () => expectNoForbiddenColors(tester, _screen),
      );
    });

    testWidgets('kleurensweep: doelpuntensport met verlies', (tester) async {
      await _open(tester, data: ReportFixtures.goalsData(home: 0, away: 4));
      expectNoForbiddenColors(tester, _screen);
    });

    testWidgets('Daan hooguit één keer per scherm', (tester) async {
      await _open(tester, flag: ReportFixtures.flag());
      expect(tester.widget(byKey('report-stats-hint')), isA<DaanBubble>());
      expect(_daans(), 1);
    });

    testWidgets('Daan: doelpuntensport legt de tijdlijn uit', (tester) async {
      await _open(tester, data: ReportFixtures.goalsData());
      expect(tester.widget(byKey('report-timeline-note')), isA<DaanBubble>());
      expect(_daans(), 1);
    });

    testWidgets('Daan: nog geen spelers, en zonder opstelling een paneel', (
      tester,
    ) async {
      await _open(
        tester,
        data: {
          ...ReportFixtures.setsData(withLineup: false),
          'bench': <Object?>[],
          'player_stats': <Object?>[],
        },
      );
      expect(tester.widget(byKey('report-stats-empty')), isA<DaanBubble>());
      expect(byKey('report-no-lineup'), findsOneWidget);
      expect(_daans(), 1);
    });

    testWidgets('uitslag-sheet: ploegen als cond-labels, cijfers in Archivo '
        'Black, Opslaan 52, geen Daan', (tester) async {
      await _open(tester, data: ReportFixtures.goalsData());
      await _tap(tester, byKey('report-edit-score'));
      _expectBoardLabel(tester, 'VV VOGELS 3');
      _expectBoardLabel(tester, 'SV MEREL 2');
      final field = tester.widget<TextField>(
        inside(byKey('report-score-home'), find.byType(TextField)),
      );
      expect(field.style!.fontFamily, 'ArchivoBlack');
      _expectSave52(tester, 'report-score-save');
      expect(_daans(_sheet), 0);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('uitslag-sheet: een formulierfout zegt Daan bovenin; een '
        'veldfout klein in dangerText 600', (tester) async {
      var calls = 0;
      await _open(
        tester,
        data: ReportFixtures.goalsData(),
        setup: (http) => http.routes[ReportFixtures.score] = (_) {
          calls++;
          return calls == 1
              ? const FakeResponse(422, {'message': 'Er ging iets mis.'})
              : const FakeResponse(422, {
                  'message': 'Ongeldig.',
                  'errors': {
                    'home_score': ['Vul een getal in.'],
                  },
                });
        },
      );
      await _tap(tester, byKey('report-edit-score'));
      await _tap(tester, byKey('report-score-save'));
      final daan = byKey('report-score-error');
      expect(inside(daan, find.byType(SettingsDaan)), findsOneWidget);
      expect(inside(daan, find.text('Er ging iets mis.')), findsOneWidget);
      expect(
        tester.getRect(daan).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('VV VOGELS 3').last).top),
      );
      expect(_daans(_sheet), 1);
      expectNoForbiddenColors(tester, _sheet);

      await _tap(tester, byKey('report-score-save'));
      expect(daan, findsNothing);
      final style = _style(tester, 'Vul een getal in.');
      expect(style.color, AssistjeDesign.dangerText);
      expect(style.fontWeight, FontWeight.w600);
      expect(_daans(_sheet), 0);
    });

    testWidgets('sets-sheet: cond-labels per set, Opslaan 52; een fout zegt '
        'Daan', (tester) async {
      await _open(
        tester,
        setup: (http) => http.on(ReportFixtures.sets, 422, {
          'message': 'Ongeldig.',
          'errors': {
            'sets': ['Een set heeft een winnaar nodig.'],
          },
        }),
      );
      await _tap(tester, byKey('report-edit-score'));
      _expectBoardLabel(tester, 'HALLEY DS1');
      _expectBoardLabel(tester, 'SET 1');
      _expectSave52(tester, 'report-sets-save');
      expect(_daans(_sheet), 0);
      expectNoForbiddenColors(tester, _sheet);

      await _tap(tester, byKey('report-sets-save'));
      final daan = byKey('report-sets-error');
      expect(inside(daan, find.byType(SettingsDaan)), findsOneWidget);
      expect(
        inside(daan, find.text('Een set heeft een winnaar nodig.')),
        findsOneWidget,
      );
      expect(_daans(_sheet), 1);
    });

    testWidgets('spelerscijfers: groepskoppen in cond met stippellijnen '
        'ertussen, labels boven de vakken, Opslaan 52, geen Daan', (
      tester,
    ) async {
      await _open(tester);
      await _tap(tester, byKey('report-player-37'));
      // De groepskop staat boven zijn vakken (een vak kan ook "Totaal"
      // heten): de eerste.
      for (final text in ['TOTAAL', 'SERVICE', 'PASS', 'AANVAL']) {
        final style = tester
            .widget<Text>(inside(_sheet, find.text(text)).first)
            .style!;
        expectCond(style);
        expect(style.fontSize, 14, reason: text);
        expect(style.color, AssistjeDesign.ink);
      }
      _expectBoardLabel(tester, 'KILLS');
      // Vijf groepen: vier stippellijnen.
      expect(inside(_sheet, find.byType(StickerDivider)), findsNWidgets(4));
      expect(
        tester.getRect(find.text('KILLS').last).bottom,
        lessThanOrEqualTo(
          tester.getRect(byKey('report-stat-attack_kills')).top,
        ),
      );
      _expectSave52(tester, 'report-stats-save');
      expect(_daans(_sheet), 0);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('spelerscijfers: een veldfout klein in dangerText 600', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) => http.on(ReportFixtures.stats, 422, {
          'message': 'Ongeldig.',
          'errors': {
            'stats.0.points': ['Te veel punten.'],
          },
        }),
      );
      await _tap(tester, byKey('report-player-37'));
      await _tap(tester, byKey('report-stats-save'));
      final style = _style(tester, 'Te veel punten.');
      expect(style.color, AssistjeDesign.dangerText);
      expect(style.fontWeight, FontWeight.w600);
      expect(byKey('report-stats-error'), findsNothing);
      expect(_daans(_sheet), 0);
    });

    testWidgets('scout-sheet, stap 1: Daan legt uit, labels in cond, '
        'stippellijn, Lezen 52', (tester) async {
      await _open(tester);
      await _tap(tester, byKey('report-import'));
      final intro = byKey('report-scout-intro');
      expect(tester.widget(intro), isA<SettingsDaan>());
      expect(_daans(_sheet), 1);
      _expectBoardLabel(tester, 'PDF');
      _expectBoardLabel(tester, 'OF PLAK DE TABEL');
      expect(inside(_sheet, find.byType(StickerDivider)), findsOneWidget);
      expectLift(_buttonFace(tester, byKey('report-scout-pick')).boxShadow, 3);
      _expectSave52(tester, 'report-scout-read');
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('scout-sheet: een fout vervangt de uitleg (één Daan)', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) => http.on(ReportFixtures.scout, 422, {
          'message': 'Kies een PDF of plak de tabel uit het rapport.',
        }),
      );
      await _tap(tester, byKey('report-import'));
      await tester.enterText(byKey('report-scout-text'), 'rommel');
      await tester.pump();
      await _tap(tester, byKey('report-scout-read'));
      expect(byKey('report-scout-intro'), findsNothing);
      final daan = byKey('report-scout-error');
      expect(inside(daan, find.byType(SettingsDaan)), findsOneWidget);
      expect(_daans(_sheet), 1);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('scout-sheet, stap 2: ploegen als stickers (de onze zon), '
        'regels als panelen zonder schaduw (onbekend perzik), Overnemen 52', (
      tester,
    ) async {
      await _open(tester, setup: _scoutRoute);
      await _openScout(tester);

      final ours = _stickerFace(tester, byKey('report-scout-team-1'));
      expect(ours.color, AssistjeDesign.sun);
      expectInkBorder(ours.border);
      expect(ours.boxShadow, isEmpty, reason: 'gekozen is plat');
      final theirs = _stickerFace(tester, byKey('report-scout-team-0'));
      expect(theirs.color, Colors.white);
      expectLift(theirs.boxShadow, 3);
      expect(
        tester.getSize(byKey('report-scout-team-0')).height,
        greaterThanOrEqualTo(44),
      );

      BoxDecoration row(int i) =>
          tester
                  .widget<Container>(
                    inside(
                      byKey('report-scout-row-$i'),
                      find.byType(Container),
                    ).first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(row(0).color, isNot(AssistjeDesign.peach));
      expectInkBorder(row(0).border);
      expect(row(0).boxShadow, isNull);
      expect(row(1).color, AssistjeDesign.peach);

      _expectBoardLabel(tester, 'WELKE PLOEG ZIJN WIJ?');
      expect(byKey('report-scout-sets'), findsOneWidget);
      _expectSave52(tester, 'report-scout-apply');
      expect(_daans(_sheet), 0);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('vlaggers-sheet: beurten als panelen zonder schaduw, kop in '
        'cond, weghalen een icoonknop van 44, Opslaan 52', (tester) async {
      await _open(
        tester,
        data: ReportFixtures.goalsData(),
        flag: ReportFixtures.flag(),
      );
      await _tap(tester, byKey('report-edit-flag'));
      for (final i in [0, 1]) {
        final panel =
            tester.widget<Container>(byKey('report-flag-shift-$i')).decoration!
                as BoxDecoration;
        expectInkBorder(panel.border);
        expect(panel.boxShadow, isNull);
      }
      final head = _style(tester, 'VANAF DE AFTRAP');
      expectCond(head);
      expect(head.fontSize, 14);
      _expectBoardLabel(tester, 'VLAGGER');
      _expectBoardLabel(tester, 'VANAF MINUUT');
      final remove = byKey('report-flag-remove-1');
      expect(tester.getSize(remove), const Size(44, 44));
      expect(tester.widget(remove), isA<StickerIconButton>());
      expect(byKey('report-flag-remove-0'), findsNothing);
      expectLift(_buttonFace(tester, byKey('report-flag-add')).boxShadow, 3);
      _expectSave52(tester, 'report-flag-save');
      expect(_daans(_sheet), 0);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('vlaggers-sheet: zonder beurten zegt Daan het', (tester) async {
      await _open(
        tester,
        data: ReportFixtures.goalsData(),
        flag: ReportFixtures.flag(shifts: const []),
      );
      await _tap(tester, byKey('report-edit-flag'));
      expect(tester.widget(byKey('report-flag-none')), isA<SettingsDaan>());
      expect(_daans(_sheet), 1);
    });

    testWidgets('vlaggers-sheet: een veldfout klein onder de beurt; een '
        'formulierfout zegt Daan', (tester) async {
      var calls = 0;
      await _open(
        tester,
        data: ReportFixtures.goalsData(),
        flag: ReportFixtures.flag(),
        setup: (http) => http.routes[ReportFixtures.flagPut] = (_) {
          calls++;
          return calls == 1
              ? const FakeResponse(422, {
                  'message': 'Ongeldig.',
                  'errors': {
                    'shifts.1.from_minute': ['Kies een latere minuut.'],
                  },
                })
              : const FakeResponse(422, {'message': 'Er ging iets mis.'});
        },
      );
      await _tap(tester, byKey('report-edit-flag'));
      await _tap(tester, byKey('report-flag-save'));
      final rowError = byKey('report-flag-row-error-1');
      expect(inside(byKey('report-flag-shift-1'), rowError), findsOneWidget);
      final style = _style(tester, 'Kies een latere minuut.');
      expect(style.color, AssistjeDesign.dangerText);
      expect(style.fontWeight, FontWeight.w600);
      expect(_daans(_sheet), 0);

      await _tap(tester, byKey('report-flag-save'));
      final daan = inside(_sheet, byKey('report-flag-error'));
      expect(inside(daan, find.byType(SettingsDaan)), findsOneWidget);
      expect(_daans(_sheet), 1);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('HIG (390×844): het scherm, het uitslag-, cijfer- en '
        'scout-sheet', (tester) async {
      await _open(tester, size: const Size(390, 844), setup: _scoutRoute);
      final handle = tester.ensureSemantics();
      Future<void> audit() async {
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      await audit();
      await _tap(tester, byKey('report-edit-score'));
      await audit();
      await _closeSheet(tester);
      await _tap(tester, byKey('report-player-37'));
      await audit();
      await _closeSheet(tester);
      await _tap(tester, byKey('report-import'));
      await audit();
      await _closeSheet(tester);
      await _openScout(tester);
      await audit();
      handle.dispose();
    }, tags: 'a11y');

    testWidgets('HIG (390×844): doelpunten, uitslag- en vlaggers-sheet', (
      tester,
    ) async {
      await _open(
        tester,
        data: ReportFixtures.goalsData(),
        flag: ReportFixtures.flag(),
        size: const Size(390, 844),
      );
      final handle = tester.ensureSemantics();
      Future<void> audit() async {
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      await audit();
      await _tap(tester, byKey('report-edit-score'));
      await audit();
      await _closeSheet(tester);
      await _tap(tester, byKey('report-edit-flag'));
      await audit();
      handle.dispose();
    }, tags: 'a11y');

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE (320×568) met grote tekst ($scale×): sets-verslag, '
          'sets-, cijfer- en scout-sheet lopen niet over', (tester) async {
        await _open(
          tester,
          data: ReportFixtures.setsData(withLineup: false),
          size: const Size(320, 568),
          textScale: scale,
          setup: _scoutRoute,
        );
        expect(tester.takeException(), isNull);
        await walkScreen(
          tester,
          _scrollable,
          () => expect(tester.takeException(), isNull),
        );

        Future<void> sheet(String open, String bottom) async {
          await _tap(tester, byKey(open));
          expect(tester.takeException(), isNull);
          await tester.ensureVisible(byKey(bottom));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        await sheet('report-edit-score', 'report-sets-save');
        await _closeSheet(tester);
        await sheet('report-player-52', 'report-stats-save');
        await _closeSheet(tester);
        await sheet('report-import', 'report-scout-read');
        await tester.enterText(byKey('report-scout-text'), 'Nr Naam Ptn');
        await tester.pump();
        await _tap(tester, byKey('report-scout-read'));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(byKey('report-scout-apply'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('SE (320×568) met grote tekst ($scale×): doelpunten, '
          'uitslag- en vlaggers-sheet lopen niet over', (tester) async {
        await _open(
          tester,
          data: ReportFixtures.goalsData(),
          flag: ReportFixtures.flag(),
          size: const Size(320, 568),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        await walkScreen(
          tester,
          _scrollable,
          () => expect(tester.takeException(), isNull),
        );

        await _tap(tester, byKey('report-edit-score'));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(byKey('report-score-save'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _closeSheet(tester);

        await _tap(tester, byKey('report-edit-flag'));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(byKey('report-flag-save'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('verslag (donker)', () {
    testWidgets('de oude vorm: 16 van de kant, geen Daan, niets scheef', (
      tester,
    ) async {
      await _open(tester, dark: true, data: ReportFixtures.goalsData());
      expect(tester.getRect(byKey('report-score-card')).left, 16);
      expect(find.byType(DaanBubble), findsNothing);
      expect(tester.widget(byKey('report-timeline-note')), isA<Text>());
      expect(byKey('report-score-tilt'), findsNothing);
      expect(byKey('report-score-tile'), findsNothing);
      expect(_tilts(tester, _scrollable), isEmpty);
      final score = tester.widget<Text>(byKey('report-score'));
      expect(score.style!.fontWeight, FontWeight.w800);
      expect(score.style!.fontFamily, isNot('ArchivoBlack'));

      await _tap(tester, byKey('report-edit-score'));
      expect(tester.widget(byKey('report-score-save')), isA<PrimaryButton>());
      expect(find.byType(SettingsFieldLabel), findsNothing);
    });

    testWidgets('sets: oude pillen, oude blad-voet, oude sheets', (
      tester,
    ) async {
      await _open(
        tester,
        dark: true,
        data: ReportFixtures.setsData(withLineup: false),
        setup: (http) {
          _scoutRoute(http);
          http.on(ReportFixtures.sets, 422, {'message': 'Er ging iets mis.'});
        },
      );
      expect(inside(byKey('report-sets'), find.byType(AppPill)), findsWidgets);
      expect(tester.widget(byKey('report-import')), isA<TextButton>());
      expect(find.byType(DaanBubble), findsNothing);
      final panel = tester.widget<Container>(byKey('report-no-lineup'));
      expect(
        (panel.decoration! as BoxDecoration).color,
        AssistjeDesign.sun.withValues(alpha: 0.18),
      );

      await _tap(tester, byKey('report-edit-score'));
      await _tap(tester, byKey('report-sets-save'));
      final error = tester.widget<Text>(
        inside(byKey('report-sets-error'), find.byType(Text)),
      );
      expect(error.style!.color, StatusColors.red600);
      expect(find.byType(DaanBubble), findsNothing);
      await _closeSheet(tester);

      await _tap(tester, byKey('report-player-52'));
      expect(tester.widget(byKey('report-stats-save')), isA<PrimaryButton>());
      expect(inside(_sheet, find.byType(StickerDivider)), findsNothing);
      await _closeSheet(tester);

      await _tap(tester, byKey('report-import'));
      expect(find.byType(DaanBubble), findsNothing);
      expect(tester.widget(byKey('report-scout-read')), isA<PrimaryButton>());
      await tester.enterText(byKey('report-scout-text'), 'Nr Naam Ptn');
      await tester.pump();
      await _tap(tester, byKey('report-scout-read'));
      expect(tester.widget(byKey('report-scout-team-1')), isA<ChoiceChip>());
      expect(
        tester.widget(byKey('report-scout-link-0')),
        isA<DropdownButton<int?>>(),
      );
    });

    testWidgets('vlaggers: oude kaart en oude sheet', (tester) async {
      await _open(
        tester,
        dark: true,
        data: ReportFixtures.goalsData(),
        flag: ReportFixtures.flag(),
      );
      expect(
        inside(byKey('report-flag-card'), find.byType(StickerDivider)),
        findsNothing,
      );
      await _tap(tester, byKey('report-edit-flag'));
      expect(tester.widget(byKey('report-flag-remove-1')), isA<IconButton>());
      expect(byKey('report-flag-shift-1'), findsNothing);
      expect(tester.widget(byKey('report-flag-save')), isA<PrimaryButton>());
      expect(find.byType(DaanBubble), findsNothing);
    });
  });
}
