import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../team/board_test_helpers.dart';
import '../team/roster_fixtures.dart';

// Het spelerdetail (`/players/:playerId`) in licht als stickers: geen eigen
// bord, wel de zes regels van het stickervel (`ontwerp/Main.dc.html`).
// Donker blijft zoals het was.

const _detail = 'GET /teams/3/players/14';

/// Het detail zoals een trainer het ziet, met de speler geblesseerd (en
/// zonder account, zodat de schakelaar er staat).
Map<String, dynamic> _managed({bool injured = true}) {
  final body = RosterFixtures.managedPlayerDetail();
  ((body['data'] as Map<String, dynamic>)['player']
          as Map<String, dynamic>)['is_injured'] =
      injured;
  return body;
}

/// Het detail van jezelf.
Map<String, dynamic> _self() {
  final body = RosterFixtures.playerDetail();
  ((body['data'] as Map<String, dynamic>)['player']
          as Map<String, dynamic>)['is_self'] =
      true;
  return body;
}

/// Start ingelogd (als trainer met [trainer]) en opent het detail van
/// speler 14. Met [size] op dat toestel (3×), met [textScale] grote tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? detail,
  bool trainer = false,
  bool dark = false,
  Size? size,
  double textScale = 1,
  String waitFor = 'player-header',
  int status = 200,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [
      RosterFixtures.membership(
        role: trainer ? 'trainer' : 'player',
        features: const {'injuries': true, 'vacations': true},
      ),
    ],
    setup: (http) => http.on(
      _detail,
      status,
      status == 200
          ? (detail ?? RosterFixtures.playerDetail())
          : {'message': 'Weg.'},
    ),
  );
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  if (size != null) tester.view.physicalSize = size * 3;
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  unawaited(container.read(routerProvider).push(AppRoutes.player(14)));
  await pumpUntilFound(tester, byKey(waitFor));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder get _screen => byKey('player-detail-screen');

Finder get _scrollable => inside(_screen, find.byType(Scrollable)).first;

BoxDecoration _box(WidgetTester tester, String key) =>
    tester
            .widget<Container>(
              find
                  .descendant(
                    of: byKey(key),
                    matching: find.byType(Container),
                    matchRoot: true,
                  )
                  .first,
            )
            .decoration!
        as BoxDecoration;

/// De tint van het [StickerTag]-label op [key].
Color _tagFill(WidgetTester tester, String key) => tester
    .widget<StickerTag>(
      find
          .descendant(
            of: byKey(key),
            matching: find.byType(StickerTag),
            matchRoot: true,
          )
          .first,
    )
    .fill;

/// De kleur van de [AppCard] (licht: de `tint`) op [key].
Color? _cardFill(WidgetTester tester, String key) => tester
    .widget<Material>(
      inside(
        find
            .descendant(
              of: byKey(key),
              matching: find.byType(AppCard),
              matchRoot: true,
            )
            .first,
        find.byType(Material),
      ).first,
    )
    .color;

void main() {
  setUpAll(loadBoardFonts);

  group('spelerdetail (licht)', () {
    testWidgets('18 van de kant, 14 tussen de blokken', (tester) async {
      await _open(tester);
      final header = tester.getRect(byKey('player-header'));
      expect(header.left, 18);
      expect(tester.getRect(_screen).right - header.right, 18);
      final achievements = tester.getRect(byKey('player-achievements'));
      expect(achievements.top - header.bottom, moreOrLessEquals(14));
      final results = tester.getRect(byKey('player-results'));
      expect(results.left, 18);
    });

    testWidgets('alles hier toont alleen: kop, prestaties, uitslagen, '
        'cijfers en aanwezigheid liggen plat met inkrand', (tester) async {
      await _open(tester);
      for (final key in [
        'player-header',
        'player-achievements',
        'player-results',
        'player-stat-rows',
        'player-attendance',
        'player-duties',
      ]) {
        await tester.scrollUntilVisible(
          byKey(key),
          200,
          scrollable: _scrollable,
        );
        expect(cardShadow(tester, byKey(key)), isEmpty, reason: key);
      }
      // De stippellijnen tussen de rijen, nergens een haarlijn.
      expect(
        inside(byKey('player-stat-rows'), find.byType(StickerDivider)),
        findsWidgets,
      );
      expect(inside(_screen, find.byType(Divider)), findsNothing);
    });

    testWidgets('kop: naam in Archivo Black 22, rugnummer als wit rondje met '
        'inkrand, aanvoerder in perzik, avatar met inkrand', (tester) async {
      await _open(tester);
      final name = tester.widget<Text>(byKey('player-name')).style!;
      expect(name.fontFamily, 'ArchivoBlack');
      expect(name.fontSize, 22);
      final number = _box(tester, 'player-shirt-number');
      expect(number.color, Colors.white);
      expectInkBorder(number.border);
      expect(_tagFill(tester, 'player-captain'), AssistjeDesign.peach);
      final avatar = tester.widget<AppAvatar>(
        inside(byKey('player-header'), find.byType(AppAvatar)),
      );
      expect(avatar.ring, AssistjeDesign.ink);
      // Geen "Jij" bij een teamgenoot, dus niets scheef.
      expect(find.byType(YouTag), findsNothing);
    });

    testWidgets('jezelf: "Jij" als het scheve zon-gele label', (tester) async {
      await _open(tester, detail: _self());
      final you = byKey('player-self');
      expect(tester.widget(you), isA<YouTag>());
      expect(tester.widget<YouTag>(you).fill, AssistjeDesign.sun);
      expect(find.byType(YouTag), findsOneWidget);
    });

    testWidgets('uitslagen als tegels: gewonnen gras, verloren roze (nooit '
        'rood), de rest wit; cijfers in Archivo Black die krimpen, labels in '
        'de smalle hoofdletter', (tester) async {
      await _open(tester);
      expect(_box(tester, 'stat-wins-tile').color, AssistjeDesign.grass);
      expect(
        _box(tester, 'stat-losses-tile').color,
        AssistjeDesign.chosenAbsent,
      );
      expect(_box(tester, 'stat-matches-tile').color, Colors.white);
      expect(_box(tester, 'stat-draws-tile').color, Colors.white);
      expectInkBorder(_box(tester, 'stat-wins-tile').border);
      expect(_box(tester, 'stat-wins-tile').boxShadow, isNull);

      final wins = byKey('stat-wins');
      expect(tester.widget<Text>(wins).style!.fontFamily, 'ArchivoBlack');
      expect(tester.widget<Text>(wins).style!.color, AssistjeDesign.ink);
      expect(
        find.ancestor(of: wins, matching: find.byType(FittedBox)),
        findsOneWidget,
      );
      expectCond(tester.widget<Text>(find.text('GEWONNEN')).style);
    });

    testWidgets('cijferrijen: kaartjes in de stickerkleuren met inkrand, het '
        'getal in Archivo Black', (tester) async {
      await _open(tester);
      await tester.scrollUntilVisible(
        byKey('stat-card-yellow'),
        200,
        scrollable: _scrollable,
      );
      final yellow = _box(tester, 'stat-card-yellow');
      expect(yellow.color, AssistjeDesign.sun);
      expectInkBorder(yellow.border);
      expect(
        tester.widget<Text>(byKey('stat-goals')).style!.fontFamily,
        'ArchivoBlack',
      );
    });

    testWidgets('aanwezigheid: ringen met het getal dat krimpt en het label '
        'in de smalle hoofdletter', (tester) async {
      await _open(tester);
      await tester.scrollUntilVisible(
        byKey('player-attendance'),
        200,
        scrollable: _scrollable,
      );
      expect(
        find.ancestor(
          of: byKey('stat-attendance-match'),
          matching: find.byType(FittedBox),
        ),
        findsOneWidget,
      );
      expectCond(tester.widget<Text>(find.text('TRAINING')).style);
    });

    testWidgets('trainer, geblesseerd: roze kaart zonder schaduw met de '
        'getekende blessure en de stickerschakelaar', (tester) async {
      await _open(tester, detail: _managed(), trainer: true);
      await tester.scrollUntilVisible(
        byKey('player-injury'),
        200,
        scrollable: _scrollable,
      );
      expect(cardShadow(tester, byKey('player-injury')), isEmpty);
      expect(_cardFill(tester, 'player-injury'), AssistjeDesign.chosenAbsent);
      expect(
        tester.widget<Glyph>(byKey('player-injury-glyph')).name,
        GlyphName.injury,
      );
      expect(
        tester.widget(byKey('player-injury-switch')),
        isA<StickerSwitch>(),
      );
      final title = tester
          .widget<Text>(find.textContaining('staat als geblesseerd'))
          .style!;
      expect(title.fontWeight, FontWeight.w700);
      expect(title.color, AssistjeDesign.ink);
      // Geblesseerd in de kop: roze label.
      expect(_tagFill(tester, 'player-injured'), AssistjeDesign.chosenAbsent);
    });

    testWidgets('trainer, fit: witte kaart, de titel blijft "Geblesseerd"', (
      tester,
    ) async {
      await _open(tester, detail: _managed(injured: false), trainer: true);
      await tester.scrollUntilVisible(
        byKey('player-injury'),
        200,
        scrollable: _scrollable,
      );
      expect(
        _cardFill(tester, 'player-injury'),
        isNot(AssistjeDesign.chosenAbsent),
      );
      expect(find.text('Geblesseerd'), findsOneWidget);
    });

    testWidgets('trainer: beheer, vakanties en vaste dagen liggen plat; de '
        'afwezige dag is roze, de andere wit, geen schaduw', (tester) async {
      await _open(tester, detail: _managed(), trainer: true);
      for (final key in [
        'player-manage',
        'player-vacations',
        'player-standing-absences',
      ]) {
        await tester.scrollUntilVisible(
          byKey(key),
          200,
          scrollable: _scrollable,
        );
        expect(cardShadow(tester, byKey(key)), isEmpty, reason: key);
      }
      final absent = _box(tester, 'player-absence-day-2');
      expect(absent.color, AssistjeDesign.chosenAbsent);
      expectInkBorder(absent.border);
      expect(absent.boxShadow, isNull);
      expect(_box(tester, 'player-absence-day-4').color, Colors.white);
      expect(find.byType(StickerChoicePill), findsNothing);
      // De kop van de vaste dagen met een tekening, niet in de clubkleur.
      expect(
        inside(
          byKey('player-standing-absences'),
          find.byWidgetPredicate(
            (w) => w is Glyph && w.name == GlyphName.agenda,
          ),
        ),
        findsOneWidget,
      );
    });

    for (final trainer in [false, true]) {
      testWidgets('kleuren (${trainer ? 'trainer' : 'teamgenoot'}): geen rood, '
          'geen Tailwind-tinten, geen haarlijnen', (tester) async {
        await _open(
          tester,
          detail: trainer ? _managed() : RosterFixtures.playerDetail(),
          trainer: trainer,
        );
        expect(
          colorsUnder(tester, _screen),
          containsAll(<Color>[AssistjeDesign.grass, AssistjeDesign.peach]),
        );
        await walkScreen(
          tester,
          _scrollable,
          () => expectNoForbiddenColors(tester, _screen),
        );
      });
    }

    testWidgets('geen Daan op een gevuld detail; bij een fout zegt Daan het, '
        'één keer', (tester) async {
      await _open(tester);
      expect(find.byType(DaanBubble), findsNothing);

      await _open(tester, status: 404, waitFor: 'player-error');
      expect(
        inside(byKey('player-error'), find.byType(DaanBubble)),
        findsOneWidget,
      );
      expect(find.byType(DaanBubble), findsOneWidget);
    });

    testWidgets('HIG: tikvlakken, labels en contrast (390×844)', (
      tester,
    ) async {
      await _open(
        tester,
        detail: _managed(),
        trainer: true,
        size: const Size(390, 844),
      );
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    }, tags: 'a11y');

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE (320×568) met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        await _open(
          tester,
          detail: _managed(),
          trainer: true,
          size: const Size(320, 568),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        await walkScreen(
          tester,
          _scrollable,
          () => expect(tester.takeException(), isNull),
        );
      });
    }
  });

  group('spelerdetail (donker)', () {
    testWidgets('de oude vorm', (tester) async {
      await _open(tester, detail: _managed(), trainer: true, dark: true);
      expect(tester.getRect(byKey('player-header')).left, 12);
      final name = tester.widget<Text>(byKey('player-name')).style!;
      expect(name.fontFamily, isNot('ArchivoBlack'));
      expect(byKey('stat-wins-tile'), findsNothing);
      expect(
        tester.widget<Text>(byKey('stat-wins')).style!.color,
        StatusColors.emerald600,
      );
      expect(
        tester.widget<Text>(byKey('stat-losses')).style!.color,
        StatusColors.red600,
      );
      expect(_tagFill(tester, 'player-captain'), AssistjeDesign.sun);
      await tester.scrollUntilVisible(
        byKey('player-injury'),
        200,
        scrollable: _scrollable,
      );
      expect(_cardFill(tester, 'player-injury'), const Color(0x26EF4444));
      expect(byKey('player-injury-glyph'), findsNothing);
      await tester.scrollUntilVisible(
        byKey('player-standing-absences'),
        200,
        scrollable: _scrollable,
      );
      expect(find.byType(StickerChoicePill), findsNWidgets(2));
    });

    testWidgets('jezelf: "Jij" blijft het rechte groene label', (tester) async {
      await _open(tester, detail: _self(), dark: true);
      expect(find.byType(YouTag), findsNothing);
      expect(_tagFill(tester, 'player-self'), AssistjeDesign.chosenPresent);
    });
  });
}
