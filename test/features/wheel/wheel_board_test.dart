import 'dart:async';
import 'dart:math' as math;

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/event/presentation/widgets/event_sticker.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../team/board_test_helpers.dart';
import 'wheel_fixtures.dart';

// Het rad (`/wheel`) in licht als stickers: geen eigen bord, wel de zes
// regels van het stickervel (`ontwerp/Main.dc.html`). Donker blijft zoals
// het was.

const _index = 'GET /teams/3/wheel';
const _spin = 'POST /teams/3/wheel/spin';

final Map<String, dynamic> _player = ApiFixtures.membership(
  features: {'wheel': true},
);

const _names = {
  17: 'Sam de Vries',
  18: 'Kim Bakker',
  21: 'Joep Smit',
  30: 'Gast Gerrit',
};

/// Legt de draai vast als id 32 (zonder koppeling) en zet hem bovenaan.
void _recordAs32(FakeHttpAdapter http, {bool withMatch = true}) {
  http.routes[_spin] = (request) {
    final body = request.body! as Map<String, dynamic>;
    final winner = body['winner_player_id'] as int?;
    final name = winner == null ? 'Coach Ronald' : _names[winner]!;
    http.on(
      _index,
      200,
      WheelFixtures.overview(
        withMatch: withMatch,
        spins: [
          WheelFixtures.spin(id: 32, winner: name, eventId: null),
          WheelFixtures.spin(),
        ],
      ),
    );
    return FakeResponse(201, {
      'data': WheelFixtures.spin(
        id: 32,
        winner: name,
        eventId: null,
        winnerPlayerId: winner,
      ),
    });
  };
}

/// Start ingelogd en opent het rad; met [size] op dat toestel (3×), met
/// [textScale] grote tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? overview,
  bool dark = false,
  Size? size,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
  int status = 200,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [_player],
    setup: (http) {
      http.on(_index, status, overview ?? WheelFixtures.overview());
      _recordAs32(http);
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
    addTearDown(tester.view.reset);
  }
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  await tester.pumpAndSettle();
  unawaited(container.read(routerProvider).push(AppRoutes.wheel));
  await pumpUntilFound(tester, byKey('wheel-screen'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder get _scrollable =>
    inside(byKey('wheel-screen'), find.byType(Scrollable)).first;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Iedereen van het team erop en draaien, met "minder beweging" (een korte
/// draai, geen confetti); Daans kaartje bij de winnaar wegtikken.
Future<void> _spinWheel(WidgetTester tester) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pump();
  await tester.scrollUntilVisible(
    byKey('wheel-fill-team'),
    200,
    scrollable: _scrollable,
  );
  await _tap(tester, byKey('wheel-fill-team'));
  await tester.scrollUntilVisible(
    byKey('wheel-spin'),
    -200,
    scrollable: _scrollable,
  );
  await _tap(tester, byKey('wheel-spin'));
  final note = find.byKey(const Key('presenter-note'));
  if (note.evaluate().isNotEmpty) {
    await tester.tap(note);
    await tester.pumpAndSettle();
  }
}

/// Het eerste vlak met een rand onder (of op) [of].
BoxDecoration _face(WidgetTester tester, Finder of) {
  for (final element
      in find
          .descendant(
            of: of,
            matching: find.byWidgetPredicate(
              (w) => w is AnimatedContainer || w is Container,
            ),
            matchRoot: true,
          )
          .evaluate()) {
    final w = element.widget;
    final d = w is AnimatedContainer
        ? w.decoration
        : (w as Container).decoration;
    if (d is BoxDecoration && d.border != null) return d;
  }
  throw StateError('geen vlak met rand onder $of');
}

/// De kleurenveger over het hele scherm.
void _sweep(WidgetTester tester) =>
    expectNoForbiddenColors(tester, byKey('wheel-screen'));

int _daans() => find.byType(DaanBubble).evaluate().length;

void main() {
  setUpAll(loadBoardFonts);

  group('rad (licht)', () {
    testWidgets('18 van de kant, 14 tussen de blokken; kaarten plat met '
        'inkrand, alleen knoppen hebben schaduw', (tester) async {
      await _open(tester);
      // Te weinig deelnemers: Daan zegt het onder het rad.
      final card = tester.getRect(byKey('wheel-card'));
      final hint = tester.getRect(byKey('wheel-min-hint'));
      expect(card.left, 18);
      expect(card.right, tester.getSize(byKey('wheel-screen')).width - 18);
      expect(hint.top - card.bottom, moreOrLessEquals(14));

      await _tap(tester, byKey('wheel-fill-team'));
      final label = tester.getRect(
        find.ancestor(
          of: find.text('WIE DOET ER MEE?'),
          matching: find.byType(SectionLabel),
        ),
      );
      expect(
        label.top - tester.getRect(byKey('wheel-card')).bottom,
        moreOrLessEquals(14),
      );
      expect(tester.getRect(byKey('wheel-participants')).left, 18);

      for (final key in ['wheel-card', 'wheel-participants', 'wheel-recent']) {
        await tester.ensureVisible(byKey(key));
        await tester.pumpAndSettle();
        expect(cardShadow(tester, byKey(key)), isEmpty, reason: key);
        final material = tester.widget<Material>(
          inside(byKey(key), find.byType(Material)).first,
        );
        final side = (material.shape! as RoundedRectangleBorder).side;
        expect(side.color, AssistjeDesign.ink, reason: key);
        expect(side.width, AssistjeDesign.stickerBorder, reason: key);
      }

      // Tikbaar: draaiknop (52), vulknoppen, koppelen, verwijderen.
      await tester.ensureVisible(byKey('wheel-spin'));
      await tester.pumpAndSettle();
      expect(tester.getSize(byKey('wheel-spin')).height, 52);
      for (final key in [
        'wheel-spin',
        'wheel-fill-team',
        'wheel-fill-present',
        'wheel-fill-bench',
        'wheel-fill-clear',
        'wheel-spin-31-unassign',
        'wheel-spin-31-delete',
      ]) {
        await tester.ensureVisible(byKey(key));
        await tester.pumpAndSettle();
        final face = _face(tester, byKey(key));
        expectInkBorder(face.border);
        expectLift(face.boxShadow, 3);
      }
    });

    testWidgets('koppen in cond; preset en spelers in de kaart', (
      tester,
    ) async {
      await _open(tester);
      for (final text in ['WIE DOET ER MEE?', 'GASTEN', 'STAF']) {
        await tester.ensureVisible(find.text(text));
        expectCond(tester.widget<Text>(find.text(text)).style);
      }
      final recent = find.text('LAATSTE 10 DRAAIEN');
      await tester.ensureVisible(recent);
      expectCond(tester.widget<Text>(recent).style);
      expect(
        inside(byKey('wheel-participants'), find.byType(StickerDivider)),
        findsNWidgets(2),
      );
      expect(
        inside(byKey('wheel-participants'), byKey('wheel-preset')),
        findsOneWidget,
      );
      expect(byKey('wheel-player-p17'), findsOneWidget);
    });

    testWidgets('de winnaar: zon-gele sticker, plat met inkrand, 2° scheef; '
        'het enige schuine ding', (tester) async {
      await _open(tester);
      await _spinWheel(tester);
      await tester.ensureVisible(byKey('wheel-winner'));
      await tester.pumpAndSettle();

      final winner = tester.widget<Container>(byKey('wheel-winner'));
      final box = winner.decoration! as BoxDecoration;
      expect(box.color, AssistjeDesign.sun);
      expectInkBorder(box.border);
      expect(box.boxShadow ?? const <BoxShadow>[], isEmpty);
      expect(box.borderRadius, BorderRadius.circular(18));

      final tilt = tester.widget<Transform>(byKey('wheel-winner-tilt'));
      final angle = math.atan2(
        tilt.transform.storage[1],
        tilt.transform.storage[0],
      );
      expect(angle * 180 / math.pi, moreOrLessEquals(-2, epsilon: 0.01));
      // Eén ding scheef per scherm.
      expect(
        inside(
          _scrollable,
          find.byWidgetPredicate(
            (w) => w is Transform && w.transform.storage[1].abs() > 0.001,
          ),
        ),
        findsOneWidget,
      );

      // Label als stickerlabel, naam in Archivo Black.
      expect(
        inside(byKey('wheel-winner'), find.byType(EventStickerTag)),
        findsOneWidget,
      );
      final name = tester.widget<Text>(byKey('wheel-winner-name'));
      expect(name.style!.fontFamily, 'ArchivoBlack');
      expect(name.style!.color, AssistjeDesign.ink);

      // Koppelen in de clubkleur, foutje wit; allebei met schaduw.
      final t = AssistjeTokens.of(tester.element(byKey('wheel-winner')));
      final assign = _face(tester, byKey('wheel-winner-assign'));
      expect(assign.color, t.primary);
      expectLift(assign.boxShadow, 3);
      final undo = _face(tester, byKey('wheel-winner-undo'));
      expect(undo.color, Colors.white);
      expectLift(undo.boxShadow, 3);

      // Na de draai zegt Daan niets meer op het scherm.
      expect(_daans(), 0);
    });

    testWidgets('geen wedstrijd: melding in inkt in de winnaarskaart', (
      tester,
    ) async {
      await _open(
        tester,
        overview: WheelFixtures.overview(withMatch: false),
        setup: (http) => _recordAs32(http, withMatch: false),
      );
      await _spinWheel(tester);
      final text = tester.widget<Text>(byKey('wheel-winner-no-match'));
      expect(text.style!.color, AssistjeDesign.ink);
    });

    testWidgets('een 422 staat klein in dangerText, nooit rood', (
      tester,
    ) async {
      await _open(
        tester,
        overview: WheelFixtures.overview(
          spins: [WheelFixtures.spin(eventId: null)],
        ),
        setup: (http) => http.on('POST /teams/3/wheel/spin/31/assign', 422, {
          'message': 'Geen aankomende wedstrijd binnen 7 dagen.',
          'errors': {
            'wheel': ['Geen aankomende wedstrijd binnen 7 dagen.'],
          },
        }),
      );
      await _tap(tester, byKey('wheel-spin-31-assign'));
      final inline = tester.widget<Text>(byKey('wheel-inline-error'));
      expect(inline.style, SettingsHint.boardErrorStyle);
      expect(inline.style!.color, isNot(StatusColors.red600));
    });

    testWidgets('kleurensweep: geen Tailwind-tinten, geen rood, geen grijze '
        'haarlijnen; ook met winnaar', (tester) async {
      await _open(tester);
      await walkScreen(tester, _scrollable, () => _sweep(tester));
      await tester.drag(_scrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await _spinWheel(tester);
      await walkScreen(tester, _scrollable, () => _sweep(tester));
    });

    testWidgets('Daan hooguit één keer: te weinig deelnemers, of de laadfout', (
      tester,
    ) async {
      await _open(tester);
      expect(_daans(), 1);
      expect(tester.widget(byKey('wheel-min-hint')), isA<DaanBubble>());
      await _tap(tester, byKey('wheel-fill-team'));
      expect(_daans(), 0);
    });

    testWidgets('laadfout: Daan in de lege staat, één keer', (tester) async {
      await _open(tester, status: 500, overview: {'message': 'Kapot.'});
      expect(byKey('wheel-error'), findsOneWidget);
      expect(_daans(), 1);
    });

    testWidgets('HIG (390×844): tikvlakken, labels en contrast, ook met '
        'winnaar', (tester) async {
      await _open(tester, size: const Size(390, 844));
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _spinWheel(tester);
      await tester.ensureVisible(byKey('wheel-winner'));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      // Contrast na de draai niet via de richtlijn: die bemonstert de
      // rechte omtrek van een gedraaide node en raakt dan de grond naast
      // de schuine winnaarskaart (1,02). De kleuren zelf staan in de
      // winnaarstest vast: inkt op wit en inkt op zon.
      handle.dispose();
    }, tags: 'a11y');

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE (320×568) met grote tekst ($scale×): niets loopt over, '
          'ook met winnaar', (tester) async {
        await _open(tester, size: const Size(320, 568), textScale: scale);
        expect(tester.takeException(), isNull);
        await walkScreen(
          tester,
          _scrollable,
          () => expect(tester.takeException(), isNull),
        );
        await tester.drag(_scrollable, const Offset(0, 5000));
        await tester.pumpAndSettle();
        await _spinWheel(tester);
        expect(tester.takeException(), isNull);
        await tester.drag(_scrollable, const Offset(0, 5000));
        await tester.pumpAndSettle();
        await walkScreen(
          tester,
          _scrollable,
          () => expect(tester.takeException(), isNull),
        );
      });

      testWidgets('SE (320×568) met grote tekst ($scale×), geen wedstrijd '
          'met winnaar: niets loopt over', (tester) async {
        await _open(
          tester,
          size: const Size(320, 568),
          textScale: scale,
          overview: WheelFixtures.overview(withMatch: false),
          setup: (http) => _recordAs32(http, withMatch: false),
        );
        await _spinWheel(tester);
        expect(tester.takeException(), isNull);
        await tester.drag(_scrollable, const Offset(0, 5000));
        await tester.pumpAndSettle();
        await walkScreen(
          tester,
          _scrollable,
          () => expect(tester.takeException(), isNull),
        );
      });
    }
  });

  group('rad (donker)', () {
    testWidgets('de oude vorm', (tester) async {
      await _open(tester, dark: true);
      final t = AssistjeTokens.of(tester.element(byKey('wheel-card')));
      expect(tester.getRect(byKey('wheel-card')).left, 12);
      // Kaarten met schaduw-API aan (in donker zonder schaduw), hint als
      // gewone regel, geen Daan.
      expect(tester.widget<AppCard>(byKey('wheel-card')).lifted, isTrue);
      expect(tester.widget(byKey('wheel-min-hint')), isA<Text>());
      expect(_daans(), 0);
      await tester.ensureVisible(byKey('wheel-spin-31-delete'));
      await tester.pumpAndSettle();
      expect(tester.widget(byKey('wheel-spin-31-delete')), isA<IconButton>());
      expect(tester.widget(byKey('wheel-spin-31-unassign')), isA<AppPill>());

      await tester.drag(_scrollable, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await _spinWheel(tester);
      await tester.ensureVisible(byKey('wheel-winner'));
      await tester.pumpAndSettle();
      // De winnaarskaart: niet scheef, haarlijn als rand, het eigen pilletje.
      expect(byKey('wheel-winner-tilt'), findsNothing);
      final box =
          tester.widget<Container>(byKey('wheel-winner')).decoration!
              as BoxDecoration;
      expect((box.border! as Border).top.color, t.lineSoft);
      expect(
        inside(byKey('wheel-winner'), find.byType(EventStickerTag)),
        findsNothing,
      );
    });

    testWidgets('een 422 in het oude rood', (tester) async {
      await _open(
        tester,
        dark: true,
        overview: WheelFixtures.overview(
          spins: [WheelFixtures.spin(eventId: null)],
        ),
        setup: (http) => http.on('POST /teams/3/wheel/spin/31/assign', 422, {
          'message': 'Geen aankomende wedstrijd binnen 7 dagen.',
          'errors': {
            'wheel': ['Geen aankomende wedstrijd binnen 7 dagen.'],
          },
        }),
      );
      await _tap(tester, byKey('wheel-spin-31-assign'));
      final inline = tester.widget<Text>(byKey('wheel-inline-error'));
      expect(inline.style!.color, StatusColors.red600);
    });
  });
}
