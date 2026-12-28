import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/fines/presentation/widgets/fines_ui.dart';
import 'package:assistje/features/savings/presentation/widgets/savings_ui.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/flat_card.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../team/board_test_helpers.dart';
import 'savings_fixtures.dart';

// De Spaarpot (`/savings`, potdetail, formulier, afreken-sheet) in licht als
// stickers: geen eigen bord, wel de zes regels van het stickervel
// (`ontwerp/Main.dc.html`) en de Boetepot als naaste familie. Donker blijft
// zoals het was.

const _list = 'GET /teams/3/savings';
const _pot3 = 'GET /teams/3/savings/3';
const _pot7 = 'GET /teams/3/savings/7';

final Map<String, dynamic> _treasurer = ApiFixtures.membership(
  role: 'trainer',
  features: {'savings': true},
);

Map<String, dynamic> _twoPots() => SavingsFixtures.overview(
  canManage: true,
  pots: [
    {
      'id': 3,
      'name': 'Trainingskamp',
      'amount_cents': 4000,
      'goal_cents': 440000,
      'months': 11,
      'member_count': 14,
      'saved_cents': 96000,
    },
    {
      'id': 7,
      'name': 'Eindfeest',
      'amount_cents': 2500,
      'goal_cents': null,
      'months': 1,
      'member_count': 2,
      'saved_cents': 5000,
    },
  ],
);

/// Start ingelogd als penningmeester op `/savings`; met [size] op dat
/// toestel (3×), met [textScale] grote tekst, met [dark] in het donker.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  bool dark = false,
  Size? size,
  double textScale = 1,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [_treasurer],
    setup: (http) => http
      ..on(_list, 200, _twoPots())
      ..on(_pot3, 200, SavingsFixtures.monthlyDetail(canManage: true))
      ..on(_pot7, 200, SavingsFixtures.oneOffDetail())
      ..on('GET /teams/3/savings/create', 200, SavingsFixtures.createOptions()),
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
  unawaited(container.read(routerProvider).push(AppRoutes.savings));
  await pumpUntilFound(tester, byKey('savings-screen'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openPot(WidgetTester tester, int id) async {
  await _tap(tester, byKey('savings-pot-$id'));
  expect(byKey('savings-pot-screen'), findsOneWidget);
}

Future<void> _openForm(WidgetTester tester) async {
  // Eén actie: de ⋯-knop voert hem meteen uit.
  await tester.tap(find.byKey(const Key('shell-actions')));
  await tester.pumpAndSettle();
  expect(byKey('savings-form'), findsOneWidget);
}

Future<void> _openSettle(WidgetTester tester) async {
  await _openPot(tester, 7);
  // Op een klein toestel met grote tekst bouwt de lijst hem pas bij scrollen.
  await tester.scrollUntilVisible(
    byKey('savings-settle-open'),
    200,
    scrollable: inside(_potScreen, find.byType(Scrollable)).first,
  );
  await _tap(tester, byKey('savings-settle-open'));
  expect(find.byType(AppSheet), findsOneWidget);
}

Finder get _potScreen => byKey('savings-pot-screen');

int _daans([Finder? within]) => within == null
    ? find.byType(DaanBubble).evaluate().length
    : inside(within, find.byType(DaanBubble)).evaluate().length;

/// De scheve dingen onder [of] (regel 5: 2 à 3 graden). De 45 graden van
/// de (onzichtbare) knopovergang van de Scaffold telt niet mee.
int _tilts(WidgetTester tester, Finder of) =>
    tester.widgetList<Transform>(inside(of, find.byType(Transform))).where((t) {
      final sin = t.transform.storage[1].abs();
      return sin > 1e-6 && sin < 0.2;
    }).length;

/// Het vlak van een vakje.
BoxDecoration _cell(WidgetTester tester, String key) =>
    tester
            .widget<AnimatedContainer>(
              inside(byKey(key), byKey('savings-cell-face')),
            )
            .decoration!
        as BoxDecoration;

void main() {
  setUpAll(loadBoardFonts);

  group('overzicht (licht)', () {
    testWidgets('18 van de kant, 14 ertussen; potten zijn tikbare stickers', (
      tester,
    ) async {
      await _open(tester);
      final width = tester.getSize(byKey('savings-screen')).width;
      final first = tester.getRect(byKey('savings-pot-3'));
      final second = tester.getRect(byKey('savings-pot-7'));
      expect(first.left, 18);
      expect(first.right, moreOrLessEquals(width - 18));
      expect(second.top - first.bottom, moreOrLessEquals(14));
      expectFlatCard(tester, byKey('savings-pot-3'), tappable: true);
      // Het bedrag in Archivo Black.
      final saved = tester.widget<Text>(byKey('savings-pot-3-saved'));
      expect(saved.style?.fontFamily, 'ArchivoBlack');
      expectNoForbiddenColors(tester, byKey('savings-screen'));
    });
  });

  group('potdetail (licht)', () {
    testWidgets('maandpot: pas en raster informeren, vakjes zijn stickers, '
        'één scheef ding', (tester) async {
      await _open(tester);
      await _openPot(tester, 3);
      final width = tester.getSize(_potScreen).width;
      final card = tester.getRect(byKey('savings-card'));
      final grid = tester.getRect(byKey('savings-grid'));
      expect(card.left, 18);
      expect(card.right, moreOrLessEquals(width - 18));
      expect(grid.top - card.bottom, moreOrLessEquals(14));

      // Regel 2: pas en raster plat met inkrand; de kop-knoppen tikbaar.
      expectFlatCard(tester, byKey('savings-card'), tappable: false);
      expectFlatCard(tester, byKey('savings-grid'), tappable: false);
      expect(tester.widget(byKey('savings-edit')), isA<StickerIconButton>());
      expect(find.byType(SavingsBoardBar), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);

      // Regel 5: alleen het percentage staat scheef.
      expect(_tilts(tester, _potScreen), 1);
      expect(
        inside(byKey('savings-ring-tile'), byKey('savings-ring')),
        findsOneWidget,
      );

      // De vakjes: betaald gras, voorbij en open roze, tikbaar schaduw 2.
      final paid = _cell(tester, 'savings-cell-p17-2026-09');
      expect(paid.color, AssistjeDesign.grass);
      expectInkBorder(paid.border);
      expectLift(paid.boxShadow, 1);
      final owed = _cell(tester, 'savings-cell-u4-2026-10');
      expect(owed.color, AssistjeDesign.chosenAbsent);
      // Tikvlak minstens 44.
      expect(
        tester.getSize(byKey('savings-cell-p17-2026-09')).height,
        greaterThanOrEqualTo(44),
      );

      // Rijen gescheiden door stippellijnen, niet door haarlijnen.
      expect(
        inside(byKey('savings-grid'), find.byType(StickerDivider)),
        findsWidgets,
      );
      expect(inside(byKey('savings-grid'), find.byType(Divider)), findsNothing);
      // Koppen in smalle hoofdletters.
      expectCond(tester.widget<Text>(find.text('DEELNEMER')).style);
      expect(_daans(_potScreen), 0);
      expectNoForbiddenColors(tester, _potScreen);
    });

    testWidgets('eenmalig: afrekenen informeert (perzik bon), knoppen met '
        'schaduw; de herinnerknop is 52', (tester) async {
      await _open(tester);
      await _openPot(tester, 7);
      await tester.ensureVisible(byKey('savings-settle'));
      await tester.pumpAndSettle();
      expectFlatCard(tester, byKey('savings-settle'), tappable: false);
      final icon = tester.widget<Container>(byKey('savings-settle-icon'));
      final face = icon.decoration! as BoxDecoration;
      expect(face.color, AssistjeDesign.peach);
      expectInkBorder(face.border);
      expectFlatCard(tester, byKey('savings-oneoff'), tappable: false);
      expect(
        tester.getSize(byKey('savings-remind')).height,
        greaterThanOrEqualTo(52),
      );
      expectNoForbiddenColors(tester, _potScreen);
    });
  });

  group('afreken-sheet (licht)', () {
    testWidgets('tekort als roze paneel met schuldinkt; Opslaan is 52', (
      tester,
    ) async {
      await _open(tester);
      await _openSettle(tester);
      await tester.enterText(byKey('savings-settle-cost'), '999');
      await tester.pumpAndSettle();
      final panel = tester.widget<Container>(
        byKey('savings-settle-diff-panel'),
      );
      final face = panel.decoration! as BoxDecoration;
      expect(face.color, AssistjeDesign.chosenAbsent);
      expectInkBorder(face.border);
      expect(face.boxShadow, isNull);
      expect(
        tester.widget<Text>(byKey('savings-settle-diff')).style?.color,
        finesOwedInk,
      );
      expect(
        tester.widget(byKey('savings-settle-submit')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('savings-settle-submit')).height, 52);
      expectCond(tester.widget<Text>(find.text('WERKELIJKE KOSTEN (€)')).style);
      expectNoForbiddenColors(tester, find.byType(AppSheet));
    });

    testWidgets('overschot groen met winstinkt', (tester) async {
      await _open(tester);
      await _openSettle(tester);
      await tester.enterText(byKey('savings-settle-cost'), '1');
      await tester.pumpAndSettle();
      final panel = tester.widget<Container>(
        byKey('savings-settle-diff-panel'),
      );
      expect(
        (panel.decoration! as BoxDecoration).color,
        AssistjeDesign.chosenPresent,
      );
      expect(
        tester.widget<Text>(byKey('savings-settle-diff')).style?.color,
        finesGainInk,
      );
    });
  });

  group('formulier (licht)', () {
    testWidgets('Daan één keer bovenin, kaarten met velden plat, labels cond, '
        'Opslaan 52', (tester) async {
      await _open(tester);
      await _openForm(tester);
      final form = byKey('savings-form');
      expect(_daans(), 1);
      expect(inside(form, byKey('savings-form-scope-info')), findsOneWidget);
      expect(
        find.descendant(
          of: byKey('savings-form-scope-info'),
          matching: find.text('Wie doet er mee?'),
        ),
        findsOneWidget,
      );
      final daan = tester.getRect(byKey('savings-form-scope-info'));
      final firstCard = tester.getRect(
        inside(form, find.byType(AppCard)).first,
      );
      expect(daan.bottom, lessThan(firstCard.top));
      expect(firstCard.left, 18);

      expect(
        find.ancestor(
          of: byKey('savings-form-without-amount'),
          matching: find.byType(SettingsToggleRow),
        ),
        findsOneWidget,
      );
      expectCond(tester.widget<Text>(find.text('NAAM')).style);
      expect(find.byType(SavingsBoardBar), findsOneWidget);
      expect(
        tester.widget(byKey('savings-form-submit')),
        isA<SettingsSaveButton>(),
      );
      await tester.ensureVisible(byKey('savings-form-submit'));
      await tester.pumpAndSettle();
      expect(tester.getSize(byKey('savings-form-submit')).height, 52);
      await walkScreen(
        tester,
        inside(form, find.byType(Scrollable)).first,
        () => expectNoForbiddenColors(tester, form),
      );
    });

    testWidgets('zonder bedrag: geen bedrag en doel, Daan blijft één', (
      tester,
    ) async {
      await _open(tester);
      await _openForm(tester);
      await _tap(tester, byKey('savings-form-without-amount'));
      expect(byKey('savings-form-amount'), findsNothing);
      expect(byKey('savings-form-goal'), findsNothing);
      expect(_daans(), 1);
      expectNoForbiddenColors(tester, byKey('savings-form'));
    });

    testWidgets('een 422 met alleen een melding: Daan zegt het in plaats van '
        'de uitleg', (tester) async {
      final (_, http) = await _open(tester);
      http.on('POST /teams/3/savings', 422, {
        'message': 'Er ging iets mis met de pot.',
        'errors': <String, dynamic>{},
      });
      await _openForm(tester);
      await tester.enterText(byKey('savings-form-name'), 'Weekendje');
      await tester.enterText(byKey('savings-form-amount'), '10');
      await _tap(tester, byKey('savings-form-submit'));
      expect(byKey('savings-form-message'), findsOneWidget);
      expect(byKey('savings-form-scope-info'), findsNothing);
      expect(_daans(), 1);
    });
  });

  group('maten', () {
    testWidgets('HIG 390×844: alles past', (tester) async {
      await _open(tester, size: const Size(390, 844));
      expect(tester.takeException(), isNull);
      await _openPot(tester, 3);
      expect(tester.takeException(), isNull);
    });

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE 320×568, $scale× tekst: overzicht, raster, formulier '
          'en sheet lopen niet over', (tester) async {
        await _open(tester, size: const Size(320, 568), textScale: scale);
        await walkScreen(
          tester,
          inside(byKey('savings-screen'), find.byType(Scrollable)).first,
          () => expect(tester.takeException(), isNull),
        );
        await _openPot(tester, 3);
        await walkScreen(
          tester,
          inside(_potScreen, find.byType(Scrollable)).first,
          () => expect(tester.takeException(), isNull),
        );
        // De rijen groeien mee: de naam past in zijn rij.
        final name = tester.getRect(find.text('Sam de Vries'));
        expect(
          name.height,
          lessThanOrEqualTo(
            tester.getSize(byKey('savings-cell-p17-2026-09')).height + 20,
          ),
        );
        Navigator.of(tester.element(_potScreen)).pop();
        await tester.pumpAndSettle();

        await _openForm(tester);
        await walkScreen(
          tester,
          inside(byKey('savings-form'), find.byType(Scrollable)).first,
          () => expect(tester.takeException(), isNull),
        );
        Navigator.of(tester.element(byKey('savings-form'))).pop();
        await tester.pumpAndSettle();

        await _openSettle(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('niet meer in het team', () {
    const paidTwice = [
      {'key': 'p33', 'ym': '2026-09', 'cents': 4000},
      {'key': 'p33', 'ym': '2026-10', 'cents': 4000},
    ];
    Map<String, dynamic> monthly({bool refunded = false}) =>
        SavingsFixtures.withFormer(
          SavingsFixtures.monthlyDetail(canManage: true),
          payments: paidTwice,
          refunded: refunded,
        );
    String text(WidgetTester tester, String key) {
      final widget = tester.widget<Text>(byKey(key));
      return (widget.data ?? widget.textSpan!.toPlainText()).replaceAll(
        '\u00a0',
        ' ',
      );
    }

    testWidgets('maandpot: apart met bedrag; raster en lijst zijn samen '
        'gelijk aan Gespaard', (tester) async {
      final (_, http) = await _open(tester);
      http
        ..on(_pot3, 200, monthly())
        ..on('POST /teams/3/savings/3/payments/refund', 200, {
          'data': {'key': 'p33', 'refunded': true},
        });
      await _openPot(tester, 3);

      // 40 + 35 + 40 of the team, 80 of Lars.
      expect(text(tester, 'savings-card-saved'), '€ 195,00');
      expect(text(tester, 'savings-grid-total'), '€ 115,00');
      expect(text(tester, 'savings-col-total-2026-09'), '€ 80,00');
      expect(
        text(tester, 'savings-former-paid-p33'),
        '€ 80,00 betaald, krijgt terug',
      );
      expect(find.text('NIET MEER IN HET TEAM'), findsOneWidget);
      // Not a participant any more: 3 of 2 × 3 cells, and nothing to uncheck.
      expect(text(tester, 'savings-card-line'), contains('3 van 6 betaald'));
      expect(byKey('savings-cell-p33-2026-09'), findsNothing);

      http.on(_pot3, 200, monthly(refunded: true));
      await _tap(tester, byKey('savings-refund-p33'));
      expect(
        http.requestsTo('POST /teams/3/savings/3/payments/refund').single.body,
        {'key': 'p33', 'refunded': true},
      );
      expect(text(tester, 'savings-former-paid-p33'), 'Terugbetaald');
      expect(text(tester, 'savings-card-saved'), '€ 115,00');
      expect(find.text('Ongedaan maken'), findsOneWidget);
    });

    testWidgets('eenmalig: niet tussen de deelnemers en niet in de teller', (
      tester,
    ) async {
      final (_, http) = await _open(tester);
      http.on(
        _pot7,
        200,
        SavingsFixtures.withFormer(
          SavingsFixtures.oneOffDetail(),
          payments: const [
            {'key': 'p33', 'ym': '2026-11', 'cents': 2500},
          ],
        ),
      );
      await _openPot(tester, 7);

      expect(byKey('savings-oneoff-p33'), findsNothing);
      expect(byKey('savings-former-p33'), findsOneWidget);
      expect(text(tester, 'savings-card-saved'), '€ 75,00');
      expect(text(tester, 'savings-card-line'), contains('1 van 2 betaald'));
    });

    testWidgets('uit de pot gehaald maar nog in het team: krijgt terug, onder '
        'een kop die klopt', (tester) async {
      final (_, http) = await _open(tester);
      http.on(
        _pot3,
        200,
        SavingsFixtures.withFormer(
          SavingsFixtures.monthlyDetail(canManage: true),
          payments: const [
            {'key': 'p33', 'ym': '2026-09', 'cents': 4000},
          ],
          inTeam: true,
        ),
      );
      await _openPot(tester, 3);

      expect(find.text('NIET MEER IN HET TEAM'), findsNothing);
      expect(find.text('DOET NIET MEER MEE'), findsOneWidget);
      expect(
        text(tester, 'savings-former-paid-p33'),
        '€ 40,00 betaald, krijgt terug',
      );
      expect(byKey('savings-refund-p33'), findsOneWidget);
      expect(byKey('savings-cell-p33-2026-09'), findsNothing);
      expect(text(tester, 'savings-card-line'), contains('3 van 6 betaald'));
    });

    testWidgets('zonder oud-leden (of met een oude server) geen extra kop', (
      tester,
    ) async {
      await _open(tester);
      await _openPot(tester, 3);
      expect(byKey('savings-former'), findsNothing);
      expect(text(tester, 'savings-grid-total'), '€ 115,00');
    });

    for (final scale in const [1.0, 2.0, 3.1]) {
      testWidgets('SE 320×568, $scale× tekst: loopt niet over', (tester) async {
        final (_, http) = await _open(
          tester,
          size: const Size(320, 568),
          textScale: scale,
        );
        http.on(_pot3, 200, monthly());
        await _openPot(tester, 3);
        await walkScreen(
          tester,
          inside(_potScreen, find.byType(Scrollable)).first,
          () => expect(tester.takeException(), isNull),
        );
      });
    }
  });
}
