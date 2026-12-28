import 'dart:async';
import 'dart:math' as math;

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/live/presentation/widgets/live_board.dart';
import 'package:assistje/features/live/presentation/widgets/live_ui.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/field_names.dart';
import '../../helpers/flat_card.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../event/event_fixtures.dart';
import '../team/board_test_helpers.dart';
import 'live_fixtures.dart';
import 'live_menu.dart';

// De rest van Wedstrijd live die niet op het bord staat, in licht als
// stickers: het penaltybord, de klokbediening met de bekerkeuze, de sheets
// voor klok/speelduur/doorgelopen rust en de sheets voor de vier soorten.
// Donker blijft zoals het was.

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  required Map<String, dynamic> live,
  bool manager = true,
  bool dark = false,
  Size? size,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [LiveFixtures.membership(manager: manager)],
    setup: (http) {
      http
        ..on(LiveFixtures.get, 200, live)
        ..on(
          'GET ${LiveFixtures.event}',
          200,
          EventFixtures.eventDetail({'competition': 'cup'}),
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
  unawaited(container.read(routerProvider).push('/events/412/live'));
  await pumpUntilFound(tester, byKey('live-screen'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _pop(WidgetTester tester, String key) async {
  Navigator.of(tester.element(byKey(key))).pop();
  await tester.pumpAndSettle();
}

/// Laat het scherm los zodat de timers stoppen.
Future<void> _close(WidgetTester tester, ProviderContainer container) async {
  container.read(routerProvider).pop();
  await tester.pumpAndSettle();
}

/// Een gelijke (1-1) bekerwedstrijd.
Map<String, dynamic> _cup(
  Map<String, dynamic> live, {
  bool manager = true,
  bool weAreHome = true,
}) => LiveFixtures.response(
  canManage: manager,
  rules: LiveFixtures.cupRules(),
  awayScore: 1,
  weAreHome: weAreHome,
  live: live,
);

Map<String, dynamic> _shootout({
  String? winner,
  bool manager = true,
  bool weAreHome = true,
}) => _cup(
  LiveFixtures.ended(
    shootout: LiveFixtures.shootout(
      us: [true, false, true],
      opp: [true, true],
      winner: winner,
    ),
  ),
  manager: manager,
  weAreHome: weAreHome,
);

/// De klok is een kwartier voorbij de rust blijven lopen, met een moment
/// (minuut 50) dat meegeschoven kan worden.
Map<String, dynamic> _overdue() => LiveFixtures.response(
  canManage: true,
  live: LiveFixtures.clock(running: true, seconds: 60 * 60),
  cards: [LiveFixtures.card(minute: 50)],
);

Map<String, dynamic> _ended() => LiveFixtures.response(
  canManage: true,
  live: LiveFixtures.clock(
    isLive: false,
    seconds: 269 * 60,
    endedAt: '2026-10-11T19:00:00+02:00',
    period: 2,
  ),
);

Finder get _panel => byKey('live-panel');
Finder get _sheet => find.byType(AppSheet).last;

int _daans([Finder? of]) =>
    (of == null ? find.byType(DaanBubble) : inside(of, find.byType(DaanBubble)))
        .evaluate()
        .length;

/// De scheve dingen op het scherm (2 à 3 graden); de 45° van de onzichtbare
/// knopovergang van de Scaffold telt niet mee.
int _tilts(WidgetTester tester, Finder of) =>
    tester.widgetList<Transform>(inside(of, find.byType(Transform))).where((t) {
      final sin = t.transform.storage[1].abs();
      return sin > 1e-6 && sin < math.sin(10 * math.pi / 180);
    }).length;

BoxDecoration _box(WidgetTester tester, Finder finder) =>
    tester.widget<Container>(finder).decoration! as BoxDecoration;

/// Het vlak van een [LivePanel].
BoxDecoration _panelBox(WidgetTester tester, String key) =>
    _box(tester, inside(byKey(key), find.byType(Container)).first);

/// Het vlak van een stickerknop ([EventChoiceSticker], [AppButtonBase]).
BoxDecoration _face(WidgetTester tester, String key) =>
    tester
            .widget<AnimatedContainer>(
              inside(byKey(key), find.byType(AnimatedContainer)).first,
            )
            .decoration!
        as BoxDecoration;

void main() {
  setUpAll(loadBoardFonts);

  group('penaltybord (licht)', () {
    testWidgets('raak gras, gemist roze, het aantal van ons zon-geel; alles '
        'plat en recht', (tester) async {
      final (container, _) = await _open(tester, live: _shootout());

      final scored = _box(
        tester,
        inside(byKey('live-shootout-row-us'), byKey('live-kick-1-scored')),
      );
      expect(scored.color, AssistjeDesign.grass);
      expectInkBorder(scored.border);
      expect(scored.boxShadow, isNull);
      expect(
        _box(tester, byKey('live-kick-2-missed')).color,
        AssistjeDesign.chosenAbsent,
      );

      final ours = _box(tester, byKey('live-shootout-score-us'));
      expect(ours.color, AssistjeDesign.sun);
      expectInkBorder(ours.border);
      expect(ours.boxShadow, isNull);
      expect(
        _box(tester, byKey('live-shootout-score-opp')).color,
        Colors.white,
      );
      final digit = tester.widget<Text>(
        inside(byKey('live-shootout-score-us'), find.byType(Text)),
      );
      expect(digit.data, '2');
      expect(digit.style?.fontFamily, 'ArchivoBlack');
      expectCond(tester.widget<Text>(find.text('STRAFSCHOPPEN')).style);

      // Regel 5: alleen het scorebord staat scheef.
      expect(_tilts(tester, byKey('live-scoreboard')), 1);
      expect(_daans(byKey('live-scoreboard')), 0);
      expectNoForbiddenColors(tester, _panel);
      await _close(tester, container);
    });

    testWidgets('bijhouden: crème panelen, knoppen in de kleur van het '
        'bolletje, terug en wissen als sticker', (tester) async {
      final (container, _) = await _open(tester, live: _shootout());

      final panel = _panelBox(tester, 'live-kick-panel-us');
      expectInkBorder(panel.border);
      expect(panel.boxShadow, isNull);
      expect(
        panel.color,
        AssistjeTokens.of(tester.element(byKey('live-kick-panel-us'))).raised,
      );
      for (final side in ['us', 'opp']) {
        final scored = _face(tester, 'live-kick-$side-scored');
        expect(scored.color, AssistjeDesign.grass);
        expectLift(scored.boxShadow, 2);
        final missed = _face(tester, 'live-kick-$side-missed');
        expect(missed.color, AssistjeDesign.chosenAbsent);
        expectLift(missed.boxShadow, 2);
        // Snel tikken: even breed en minstens 44 hoog.
        final a = tester.getSize(byKey('live-kick-$side-scored'));
        expect(a, tester.getSize(byKey('live-kick-$side-missed')));
        expect(a.height, greaterThanOrEqualTo(44));
      }
      expectLift(_face(tester, 'live-shooter').boxShadow, 2);
      expectLift(_face(tester, 'live-shootout-undo').boxShadow, 1);
      expectLift(_face(tester, 'live-shootout-clear').boxShadow, 1);
      expect(
        tester.widget<Text>(find.text('Strafschoppen wissen')).style?.color,
        AssistjeDesign.dangerText,
      );
      await _close(tester, container);
    });

    testWidgets('uit: zij staan boven, wij onder', (tester) async {
      final (container, _) = await _open(
        tester,
        live: _shootout(weAreHome: false),
      );
      expect(
        tester.getTopLeft(byKey('live-shootout-row-opp')).dy,
        lessThan(tester.getTopLeft(byKey('live-shootout-row-us')).dy),
      );
      await _close(tester, container);
    });

    for (final (winner, fill) in [
      ('us', AssistjeDesign.grass),
      ('opp', AssistjeDesign.chosenAbsent),
    ]) {
      testWidgets('beslist ($winner): een plat vlak, nooit rood', (
        tester,
      ) async {
        final (container, _) = await _open(
          tester,
          live: _shootout(winner: winner, manager: false),
          manager: false,
        );
        final box = _panelBox(tester, 'live-shootout-winner');
        expect(box.color, fill);
        expectInkBorder(box.border);
        expect(box.boxShadow, isNull);
        expectNoForbiddenColors(tester, _panel);
        await _close(tester, container);
      });
    }

    testWidgets('de nemer kiezen: één kaart, plat met inkrand, gekozen '
        'zon-geel', (tester) async {
      final (container, _) = await _open(tester, live: _shootout());
      await _tap(tester, byKey('live-shooter'));
      final list = byKey('live-shooter-list');
      expect(inside(list, find.byType(AppCard)), findsOneWidget);
      expectFlatCard(tester, list);
      expect(inside(list, find.byType(StickerDivider)), findsNWidgets(2));
      Color? fill(String key) => tester
          .widget<Material>(inside(byKey(key), find.byType(Material)).first)
          .color;
      expect(fill('live-shooter-none'), AssistjeDesign.sun);
      expect(fill('live-shooter-21'), Colors.transparent);
      expect(
        tester.getSize(byKey('live-shooter-21')).height,
        greaterThanOrEqualTo(44),
      );
      expect(_daans(_sheet), 0);
      expectNoForbiddenColors(tester, _sheet);
      await _pop(tester, 'live-shooter-list');
      await _close(tester, container);
    });
  });

  group('klokbediening (licht)', () {
    testWidgets('18 van de kant; op rust: volgend deel in een crème paneel, '
        'gelijkzetten achter ⋯', (tester) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(canManage: true),
      );
      final width = tester.getSize(byKey('live-screen')).width;
      final card = tester.getRect(_panel);
      expect(card.left, 18);
      expect(card.right, moreOrLessEquals(width - 18));
      final field = tester.getRect(byKey('match-field'));
      expect(card.top - field.bottom, moreOrLessEquals(14, epsilon: 1));

      expectCond(tester.widget<Text>(find.text('2E HELFT VANAF MINUUT')).style);
      await expectNamedFields(tester);
      final next = find.ancestor(
        of: byKey('live-next'),
        matching: find.byType(LivePanel),
      );
      expect(next, findsOneWidget);
      final box = _box(tester, inside(next, find.byType(Container)).first);
      expectInkBorder(box.border);
      expect(box.boxShadow, isNull);

      expect(byKey('live-clock-set'), findsNothing);
      expect(await liveMenu(tester), contains('live-clock-set'));
      expect(inside(_panel, find.byType(TextButton)), findsNothing);
      expectNoForbiddenColors(tester, _panel);
      await _close(tester, container);
    });

    testWidgets('doorgelopen rust: melding en rustknop perzik, geen amber', (
      tester,
    ) async {
      final (container, _) = await _open(tester, live: _overdue());
      expect(byKey('live-overdue'), findsOneWidget);
      final pause = _face(tester, 'live-pause');
      expect(pause.color, AssistjeDesign.peach);
      expectLift(pause.boxShadow, 2);
      expectNoForbiddenColors(tester, _panel);
      await _close(tester, container);
    });

    testWidgets('nog niet begonnen: te laat aan is een sticker, daarna een '
        'minuutveld', (tester) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(
          canManage: true,
          live: LiveFixtures.clock(isLive: false, seconds: 0),
          homeScore: null,
          awayScore: null,
          goals: const [],
          subs: const [],
          cards: const [],
          moments: const [],
          reactions: const <String, dynamic>{},
        ),
      );
      expectLift(_face(tester, 'live-late-start').boxShadow, 1);
      await _tap(tester, byKey('live-late-start'));
      await expectNamedFields(tester);
      expect(byKey('live-start-minute'), findsOneWidget);
      expectCond(tester.widget<Text>(find.text('VANAF MINUUT')).style);
      expectNoForbiddenColors(tester, _panel);
      await _close(tester, container);
    });

    testWidgets('beker beslissen: zin en twee knoppen van 44; '
        'alleen strafschoppen in de clubkleur', (tester) async {
      final (container, _) = await _open(
        tester,
        live: _cup(LiveFixtures.ended()),
      );
      final decide = byKey('live-decide');
      // Eronder staat niets meer (speelduur en wissen zitten achter ⋯), dus
      // geen eigen stippellijn.
      expect(inside(decide, find.byType(StickerDivider)), findsNothing);
      expect(
        _face(tester, 'live-shootout-start').color,
        AssistjeTokens.of(tester.element(decide)).primary,
      );
      expect(_face(tester, 'live-extra-time').color, Colors.white);
      for (final key in ['live-shootout-start', 'live-extra-time']) {
        expectLift(_face(tester, key).boxShadow, 2);
        expect(tester.getSize(byKey(key)).height, greaterThanOrEqualTo(44));
      }
      // Na de eindfluit is Goal niet meer groen: de bekerkeuze is de stap.
      expect(_face(tester, 'live-add-goal').color, Colors.white);
      // Wissen zit achter ⋯, rood.
      await liveMenuTap(tester, 'live-reset');
      expect(find.text('Verslag wissen'), findsOneWidget);
      await _tap(tester, byKey('live-confirm-cancel'));
      expect(_daans(byKey('live-scoreboard')), 0);
      expectNoForbiddenColors(tester, _panel);
      await _close(tester, container);
    });
  });

  group('kloksheets (licht)', () {
    testWidgets('gelijkzetten: Daan bovenin, labels cond, hoofdactie 52', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(canManage: true),
      );
      await liveMenuTap(tester, 'live-clock-set');
      await expectNamedFields(tester);
      expect(_daans(_sheet), 1);
      expect(
        tester.getRect(byKey('live-sheet-daan')).bottom,
        lessThan(tester.getRect(byKey('live-clock-minute')).top),
      );
      expectCond(tester.widget<Text>(find.text('MINUTEN')).style);
      expectCond(tester.widget<Text>(find.text('SECONDEN')).style);
      expect(
        tester.widget(byKey('live-clock-save')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('live-clock-save')).height, 52);
      expectNoForbiddenColors(tester, _sheet);
      await _pop(tester, 'live-clock-sheet');
      await _close(tester, container);
    });

    testWidgets('speelduur: Daan, voorstel als sticker, hoofdactie 52', (
      tester,
    ) async {
      final (container, _) = await _open(tester, live: _ended());
      await liveMenuTap(tester, 'live-duration');
      expect(_daans(_sheet), 1);
      expectLift(_face(tester, 'live-duration-suggest').boxShadow, 1);
      expect(tester.getSize(byKey('live-duration-save')).height, 52);
      expectNoForbiddenColors(tester, _sheet);
      // Het voorstel overnemen zet het veld goed en verdwijnt.
      await _tap(tester, byKey('live-duration-suggest'));
      expect(inside(_sheet, find.text('90')), findsOneWidget);
      expect(byKey('live-duration-suggest'), findsNothing);
      await expectNamedFields(tester);
      await _pop(tester, 'live-duration-sheet');
      await _close(tester, container);
    });

    testWidgets('doorgelopen rust: Daan vraagt het, twee even zware panelen', (
      tester,
    ) async {
      final (container, http) = await _open(
        tester,
        live: _overdue(),
        setup: (http) => http.on(
          LiveFixtures.post('next'),
          200,
          LiveFixtures.response(canManage: true),
        ),
      );
      await _tap(tester, byKey('live-overdue'));
      expect(_daans(_sheet), 1);
      await expectNamedFields(tester);
      for (final side in ['break', 'next']) {
        final box = _panelBox(tester, 'live-overrun-panel-$side');
        expectInkBorder(box.border);
        expect(box.boxShadow, isNull);
        expect(
          tester.widget(byKey('live-overrun-$side')),
          isA<SettingsSaveButton>(),
        );
        expect(tester.getSize(byKey('live-overrun-$side')).height, 52);
      }
      expect(
        tester.widget<Text>(find.text('De rust begint nu')).style?.fontFamily,
        'ArchivoBlack',
      );
      // Het moment na de grens mag meeschuiven.
      expect(byKey('live-overrun-trim'), findsOneWidget);
      expectNoForbiddenColors(tester, _sheet);
      await _tap(tester, byKey('live-overrun-next'));
      final body =
          http.requestsTo(LiveFixtures.post('next')).single.body!
              as Map<String, dynamic>;
      expect(body['minute'], 45);
      await _close(tester, container);
    });
  });

  group('gebeurtenis toevoegen (licht)', () {
    testWidgets('vier soorten 2 bij 2, 44 hoog; alleen Goal groen', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(canManage: true),
      );
      final keys = ['goal', 'opponent', 'sub', 'other'];
      final rects = [
        for (final k in keys) tester.getRect(byKey('live-add-$k')),
      ];
      // Twee rijen van twee, even breed, in het paneel boven de klok.
      expect(rects[0].top, rects[1].top);
      expect(rects[2].top, rects[3].top);
      expect(rects[2].top, greaterThan(rects[0].bottom));
      expect(rects[0].width, moreOrLessEquals(rects[1].width));
      expect(rects[0].left, rects[2].left);
      expect(rects[2].bottom, lessThan(tester.getRect(byKey('live-next')).top));
      for (final (i, k) in keys.indexed) {
        expect(rects[i].height, greaterThanOrEqualTo(44), reason: k);
        expect(
          _face(tester, 'live-add-$k').color,
          k == 'goal'
              ? AssistjeTokens.of(tester.element(_panel)).primary
              : Colors.white,
          reason: k,
        );
      }
      expect(
        [
          for (final k in keys)
            tester.widget<LiveButton>(byKey('live-add-$k')).label,
        ],
        ['Goal', 'Tegen', 'Wissel', 'Overige'],
      );
      expectNoForbiddenColors(tester, _panel);
      await _close(tester, container);
    });

    testWidgets('grote tekst op een smal toestel: de soorten onder elkaar', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(canManage: true),
        size: const Size(320, 568),
        textScale: 3.12,
      );
      final goal = tester.getRect(byKey('live-add-goal'));
      final against = tester.getRect(byKey('live-add-opponent'));
      expect(against.top, greaterThan(goal.bottom));
      expect(against.left, goal.left);
      expect(tester.takeException(), isNull);
      await _close(tester, container);
    });

    testWidgets('goal: spelerslijst opent meteen; labels cond, spelerskeuze '
        'als sticker, geen Daan, minuut onderaan, Toevoegen 52', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(canManage: true),
      );
      await _tap(tester, byKey('live-add-goal'));
      expect(byKey('live-player-list'), findsOneWidget);
      expect(find.text('Scorer'), findsOneWidget);
      await _pop(tester, 'live-player-list');
      // Geen tabbladen meer: de soort is gekozen op het scherm.
      expect(inside(_sheet, find.byType(AppTabPills<Object>)), findsNothing);
      expect(_daans(_sheet), 0);
      for (final label in ['MINUUT', 'SCORER', 'ASSISTJE (OPTIONEEL)']) {
        expectCond(tester.widget<Text>(find.text(label)).style);
      }
      // De minuut staat al goed: onder de keuzes.
      expect(
        tester.getRect(byKey('live-add-minute')).top,
        greaterThan(tester.getRect(byKey('live-pick-assist')).bottom),
      );
      expectLift(_face(tester, 'live-pick-scorer').boxShadow, 2);
      expect(
        tester.getSize(byKey('live-pick-scorer')).height,
        greaterThanOrEqualTo(44),
      );
      expect(
        tester.widget(byKey('live-add-submit')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('live-add-submit')).height, 52);
      // Het vinkje voor een eigen doelpunt van de tegenstander is weg.
      expect(byKey('live-opponent-own-goal'), findsNothing);
      expect(byKey('live-own-goal-hint'), findsNothing);
      expectNoForbiddenColors(tester, _sheet);
      await _pop(tester, 'live-add-sheet');
      await _close(tester, container);
    });

    testWidgets('wissel: eerst Eruit, dan meteen Erin; vier tikken', (
      tester,
    ) async {
      final (container, http) = await _open(
        tester,
        live: LiveFixtures.response(canManage: true),
        setup: (http) => http.on(
          'POST ${LiveFixtures.event}/subs',
          201,
          LiveFixtures.response(canManage: true),
        ),
      );
      await _tap(tester, byKey('live-add-sub'));
      expect(find.text('Eruit'), findsOneWidget);
      await _tap(tester, byKey('live-player-21'));
      expect(find.text('Erin'), findsOneWidget);
      // Erin: de bank bovenaan, en wie eruit gaat staat er niet in.
      expect(byKey('live-player-21'), findsNothing);
      await _tap(tester, byKey('live-player-20'));
      expect(byKey('live-player-list'), findsNothing);
      await _tap(tester, byKey('live-add-submit'));
      expect(http.requestsTo('POST ${LiveFixtures.event}/subs'), hasLength(1));
      expect(byKey('live-add-sheet'), findsNothing);
      await _close(tester, container);
    });

    testWidgets('eigen doelpunt tegenstander: geen maker, Daan legt uit, '
        'een goal zonder speler', (tester) async {
      final (container, http) = await _open(
        tester,
        live: LiveFixtures.response(canManage: true),
        setup: (http) => http.on(
          'POST ${LiveFixtures.event}/goals',
          201,
          LiveFixtures.response(canManage: true, homeScore: 2),
        ),
      );
      // Een regel bovenaan de spelerslijst, geen vinkje.
      await _tap(tester, byKey('live-add-goal'));
      await _tap(tester, byKey('live-player-opponent-own-goal'));
      // Geen assist meer, wel Daans uitleg; de maker zegt wat het is.
      expect(
        inside(
          byKey('live-pick-scorer'),
          find.text('Eigen doelpunt van de tegenstander'),
        ),
        findsOneWidget,
      );
      expect(byKey('live-pick-assist'), findsNothing);
      expect(_daans(_sheet), 1);

      await tester.ensureVisible(byKey('live-add-submit'));
      await _tap(tester, byKey('live-add-submit'));
      final body =
          http.requestsTo('POST ${LiveFixtures.event}/goals').single.body!
              as Map<String, dynamic>;
      expect(body['type'], 'goal');
      expect(body['opponent_own_goal'], isTrue);
      expect(body.containsKey('player_id'), isFalse);
      await _close(tester, container);
    });

    testWidgets('spelers: veld en bank elk een kaart met een smalle kop, '
        'plat met inkrand', (tester) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(canManage: true),
      );
      await _tap(tester, byKey('live-add-goal'));
      final list = byKey('live-player-list');
      final cards = inside(list, find.byType(AppCard));
      expect(cards, findsNWidgets(3));
      expectFlatCard(tester, cards.at(0), reason: 'eigen doelpunt');
      expectFlatCard(tester, cards.at(1), reason: 'veld');
      expectFlatCard(tester, cards.at(2), reason: 'bank');
      expectCond(tester.widget<Text>(find.text('OP HET VELD')).style);
      expect(inside(list, find.byType(ListTile)), findsNothing);
      expectNoForbiddenColors(tester, _sheet);
      await _tap(tester, byKey('live-player-21'));
      expect(find.text('7 · Sem de Wit'), findsOneWidget);
      await _pop(tester, 'live-add-sheet');
      await _close(tester, container);
    });

    testWidgets('overige: gekozen soort zon-geel en plat, de rest wit met '
        'schaduw 2; Daan alleen bij een moment', (tester) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(canManage: true),
      );
      await _tap(tester, byKey('live-add-other'));
      // Een kaart: niets uit te leggen.
      expect(_daans(_sheet), 0);
      final card = _face(tester, 'live-kind-card');
      expect(card.color, AssistjeDesign.sun);
      expect(card.boxShadow, isEmpty);
      final moment = _face(tester, 'live-kind-woodwork');
      expect(moment.color, Colors.white);
      expectLift(moment.boxShadow, 1);
      expect(
        tester.getSize(byKey('live-kind-woodwork')).height,
        greaterThanOrEqualTo(44),
      );
      expect(find.byType(StickerChoicePill), findsNothing);
      expectCond(tester.widget<Text>(find.text('KLEUR')).style);
      expectNoForbiddenColors(tester, _sheet);

      await _tap(tester, byKey('live-kind-woodwork'));
      expect(_daans(_sheet), 1);
      expectNoForbiddenColors(tester, _sheet);
      await _pop(tester, 'live-add-sheet');
      await _close(tester, container);
    });

    testWidgets('een 422: Daan zegt het in plaats van de uitleg', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(canManage: true),
        setup: (http) =>
            http.on('POST ${LiveFixtures.event}/opponent-goal', 422, {
              'message': 'De minuut klopt niet.',
              'errors': {
                'minute': ['De minuut klopt niet.'],
              },
            }),
      );
      await _tap(tester, byKey('live-add-opponent'));
      await _tap(tester, byKey('live-add-submit'));
      expect(byKey('live-add-sheet'), findsOneWidget);
      expect(_daans(), 1);
      expect(
        inside(byKey('live-add-daan'), find.text('De minuut klopt niet.')),
        findsOneWidget,
      );
      // Opnieuw openen begint schoon: weer de uitleg.
      await _pop(tester, 'live-add-sheet');
      await _tap(tester, byKey('live-add-opponent'));
      expect(
        inside(
          byKey('live-add-daan'),
          find.text('Voegt een doelpunt voor de tegenstander toe.'),
        ),
        findsOneWidget,
      );
      await _pop(tester, 'live-add-sheet');
      await _close(tester, container);
    });
  });

  group('minuutveld', () {
    for (final dark in [false, true]) {
      testWidgets('${dark ? 'donker' : 'licht'}: Archivo Black 17', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.dark(null) : AppTheme.light(null),
            home: Scaffold(
              body: Center(
                child: LiveMinuteField(value: 45, onChanged: (_) {}),
              ),
            ),
          ),
        );
        final style = tester.widget<EditableText>(find.text('45')).style;
        expect(style.fontSize, 17);
        expect(style.fontFamily, 'ArchivoBlack');
        expect(style.fontWeight, FontWeight.w900);
        expect(style.fontFeatures, const [FontFeature.tabularFigures()]);
      });

      for (final scale in [1.0, 2.0, 3.12]) {
        testWidgets('${dark ? 'donker' : 'licht'}, tekst $scale×: '
            'drie cijfers passen', (tester) async {
          Future<void> pump(double room) => tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.dark(null) : AppTheme.light(null),
              home: MediaQuery.withClampedTextScaling(
                minScaleFactor: scale,
                maxScaleFactor: scale,
                child: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: room,
                      child: Align(
                        child: LiveMinuteField(
                          value: 120,
                          width: 64,
                          onChanged: (_) {},
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          await pump(320);
          final width = tester.getSize(find.byType(LiveMinuteField)).width;
          if (scale == 1) {
            expect(width, 64);
          } else {
            expect(width, greaterThan(64));
          }
          final editable = tester
              .state<EditableTextState>(find.byType(EditableText))
              .renderEditable;
          expect(editable.maxScrollExtent, 0);
          // Begrensd op de ruimte die er is.
          await pump(70);
          expect(
            tester.getSize(find.byType(LiveMinuteField)).width,
            lessThanOrEqualTo(70),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('maten', () {
    // Het scherm en elke sheet, op dit toestel en deze tekstgrootte.
    Future<void> everything(
      WidgetTester tester,
      Size size,
      double scale,
    ) async {
      Future<void> walk(Finder of) => walkScreen(
        tester,
        inside(
          of,
          find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        ).first,
        () => expect(tester.takeException(), isNull),
      );

      Future<void> sheet(List<Finder> taps) async {
        // Terug naar boven: de lijst bouwt het paneel lui.
        tester
            .state<ScrollableState>(
              inside(byKey('live-screen'), find.byType(Scrollable)).first,
            )
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        for (final finder in taps) {
          await _tap(tester, finder);
        }
        // Een soort opent meteen de spelerslijst erboven: elke sheet langs,
        // van boven naar beneden.
        while (find.byType(AppSheet).evaluate().isNotEmpty) {
          await walk(_sheet);
          Navigator.of(tester.element(_sheet)).pop();
          await tester.pumpAndSettle();
        }
      }

      final menu = byKey('shell-actions');

      final (container, http) = await _open(
        tester,
        live: _shootout(),
        size: size,
        textScale: scale,
      );
      await walk(byKey('live-screen'));
      await sheet([byKey('live-shooter')]);

      // Dezelfde sessie, telkens een andere stand via de poll.
      Future<void> show(Map<String, dynamic> live) async {
        http.on(LiveFixtures.get, 200, live);
        container.read(routerProvider).pop();
        await tester.pumpAndSettle();
        unawaited(container.read(routerProvider).push('/events/412/live'));
        await pumpUntilFound(tester, byKey('live-screen'));
        await tester.pumpAndSettle();
        await walk(byKey('live-screen'));
      }

      await show(_cup(LiveFixtures.ended()));
      await sheet([menu, byKey('live-duration')]);
      await show(_overdue());
      await sheet([byKey('live-overdue')]);
      await show(LiveFixtures.response(canManage: true));
      await sheet([menu]);
      await sheet([menu, byKey('live-clock-set')]);
      await sheet([byKey('live-add-goal')]);
      await sheet([byKey('live-add-goal'), byKey('live-player-21')]);
      await sheet([byKey('live-add-opponent')]);
      await sheet([byKey('live-add-sub')]);
      await sheet([byKey('live-add-other')]);
      expect(tester.takeException(), isNull);
      await _close(tester, container);
    }

    testWidgets('HIG 390×844: alles past', (tester) async {
      await everything(tester, const Size(390, 844), 1);
    });

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE 320×568, $scale× tekst: scherm en sheets lopen niet '
          'over', (tester) async {
        await everything(tester, const Size(320, 568), scale);
      });
    }
  });
}
