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
import '../profile/profile_fixtures.dart';
import 'board_test_helpers.dart';
import 'roster_fixtures.dart';

// De selectie (`/team`) in licht als stickers: geen eigen bord, wel de zes
// regels van het stickervel (`ontwerp/Main.dc.html`). Donker blijft zoals
// het was.

const _roster = 'GET /teams/3/team';
const _profile = 'GET /teams/3/profile';

/// Een tweede middenvelder: dat ben jij (player-id 15 in je profiel).
Map<String, dynamic> _me() => {
  ...RosterFixtures.sam(),
  'id': 15,
  'shirt_number': 10,
  'name': 'Mo Mijzelf',
  'avatar_url': null,
};

/// Sam, jij (beide middenvelders), een geblesseerde verdediger en de
/// gastkeeper.
Map<String, dynamic> _fullRoster() => RosterFixtures.roster(
  players: [
    RosterFixtures.sam(),
    _me(),
    {
      ...RosterFixtures.sam(),
      'id': 16,
      'shirt_number': 4,
      'name': 'Bo Blessure',
      'position': 'CB',
      'avatar_url': null,
      'is_injured': true,
    },
    RosterFixtures.guestKeeper(),
  ],
);

/// Start ingelogd en opent `/team`. Met [size] op dat toestel (3×), met
/// [textScale] grote tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? roster,
  Map<String, bool> features = const {'agreements': true},
  bool dark = false,
  bool withProfile = true,
  Size? size,
  double textScale = 1,
  String waitFor = 'roster-section-mid',
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [RosterFixtures.membership(features: features)],
    setup: (http) {
      if (roster != null) http.on(_roster, 200, roster);
      if (withProfile) {
        http.on(
          _profile,
          200,
          ProfileFixtures.profile(
            player: {...ProfileFixtures.player(), 'id': 15},
          ),
        );
      }
    },
  );
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  if (size != null) tester.view.physicalSize = size * 3;
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  container.read(routerProvider).go(AppRoutes.team);
  await pumpUntilFound(tester, byKey(waitFor));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder get _scrollable =>
    inside(byKey('team-screen'), find.byType(Scrollable)).first;

/// De kaart (onder het label) van sectie [key].
Finder _card(String key) => inside(byKey(key), find.byType(AppCard)).first;

void main() {
  setUpAll(loadBoardFonts);

  group('team (licht)', () {
    testWidgets('18 van de kant, 14 tussen de kaarten', (tester) async {
      await _open(tester, roster: _fullRoster());
      final agreements = tester.getRect(byKey('roster-agreements'));
      final coaches = tester.getRect(_card('roster-section-coaches'));
      final def = tester.getRect(_card('roster-section-def'));
      expect(agreements.left, 18);
      expect(coaches.left, 18);
      expect(def.left, 18);
      final screen = tester.getRect(byKey('team-screen'));
      expect(screen.right - agreements.right, 18);
      // Tussen de kaart en het volgende label 14.
      expect(
        tester.getRect(byKey('roster-section-coaches')).top - agreements.bottom,
        moreOrLessEquals(14),
      );
    });

    testWidgets('spelers zijn tikbaar (schaduw 4), coaches tonen alleen '
        '(plat); labels in de smalle hoofdletter in inkt; stippellijnen '
        'in plaats van haarlijnen', (tester) async {
      await _open(tester, roster: _fullRoster());
      expectLift(cardShadow(tester, byKey('roster-section-mid')), 4);
      expectLift(cardShadow(tester, byKey('roster-section-def')), 4);
      expectLift(cardShadow(tester, byKey('roster-section-guests')), 4);
      expect(cardShadow(tester, byKey('roster-section-coaches')), isEmpty);

      final label = tester.widget<Text>(
        inside(byKey('roster-section-coaches'), find.byType(Text)).first,
      );
      expectCond(label.style);
      expect(label.style!.color, AssistjeDesign.ink);

      expect(inside(byKey('team-screen'), find.byType(Divider)), findsNothing);

      // Naam 700 15 in inkt, positie 13, inktpijltje van 14.
      final name = tester
          .widget<Text>(
            inside(byKey('roster-player-14'), find.text('Sam de Vries')),
          )
          .style!;
      expect(name.fontSize, 15);
      expect(name.fontWeight, FontWeight.w700);
      expect(name.color, AssistjeDesign.ink);
      expect(
        tester
            .widget<Text>(
              inside(
                byKey('roster-player-14'),
                find.text('Centrale middenvelder'),
              ),
            )
            .style!
            .fontSize,
        13,
      );
      final chevron = tester.widget<Icon>(
        inside(byKey('roster-player-14'), find.byType(Icon)).last,
      );
      expect(chevron.size, 14);
      expect(chevron.color, AssistjeDesign.ink);
      // Avatars als sticker met inkrand.
      final avatar = tester.widget<AppAvatar>(
        inside(byKey('roster-player-14'), find.byType(AppAvatar)),
      );
      expect(avatar.ring, AssistjeDesign.ink);
      expect(avatar.ringWidth, AssistjeDesign.stickerBorder);
    });

    testWidgets('jouw rij: zon-gele sticker met schaduw 2 en marge 2/6, '
        'zonder stippellijn erboven en zonder Jij-label', (tester) async {
      await _open(tester, roster: _fullRoster());
      final mine = byKey('roster-player-mine');
      expect(mine, findsOneWidget);
      // Het is de rij van speler 15, en die tikt nog naar het detail.
      expect(inside(mine, byKey('roster-player-15')), findsOneWidget);
      final box = tester.widget<DecoratedBox>(mine).decoration as BoxDecoration;
      expectLift(box.boxShadow, 2);
      expect(box.borderRadius, BorderRadius.circular(12));
      final face = tester.widget<Material>(
        inside(mine, find.byType(Material)).first,
      );
      expect(face.color, AssistjeDesign.sun);

      final card = tester.getRect(_card('roster-section-mid'));
      final rect = tester.getRect(mine);
      expect(rect.left - card.left, 6);
      expect(card.right - rect.right, 6);

      // Sam, dan jij: geen stippellijn tussen (jouw rij is zelf een
      // sticker).
      expect(
        inside(byKey('roster-section-mid'), find.byType(StickerDivider)),
        findsNothing,
      );
      // De gele rij zegt het al; VoiceOver hoort het nog wel.
      expect(find.byType(YouTag), findsNothing);
      expect(
        inside(
          mine,
          find.byWidgetPredicate(
            (w) => w is Text && (w.semanticsLabel ?? '').endsWith(', jij'),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ook onder jouw rij geen stippellijn, wel tussen de rest', (
      tester,
    ) async {
      Map<String, dynamic> mid(int id, int number, String name) => {
        ..._me(),
        'id': id,
        'shirt_number': number,
        'name': name,
      };
      await _open(
        tester,
        roster: RosterFixtures.roster(
          players: [_me(), mid(21, 21, 'Lot Later'), mid(22, 22, 'Max Midden')],
        ),
      );
      // Jij | Lot - - Max: alleen de streep tussen Lot en Max.
      final divider = inside(
        byKey('roster-section-mid'),
        find.byType(StickerDivider),
      );
      expect(divider, findsOneWidget);
      expect(
        tester.getTopLeft(divider).dy,
        greaterThan(tester.getTopLeft(byKey('roster-player-21')).dy),
      );
    });

    testWidgets('zonder profiel staat er niemand geel', (tester) async {
      await _open(tester, roster: _fullRoster(), withProfile: false);
      expect(byKey('roster-player-mine'), findsNothing);
      expect(find.byType(YouTag), findsNothing);
      expect(
        inside(byKey('roster-section-mid'), find.byType(StickerDivider)),
        findsOneWidget,
      );
    });

    testWidgets('gast in perzik, geblesseerd en vakantie als zachte '
        'stickers; geen schaduw op labels', (tester) async {
      await _open(tester, roster: _fullRoster());
      final guest = tester.widget<StickerTag>(
        inside(byKey('roster-player-31'), find.byType(StickerTag)),
      );
      expect(guest.fill, AssistjeDesign.peach);
      final injured = tester.widget<StatusSticker>(byKey('roster-injured-16'));
      expect(injured.fill, AssistjeDesign.chosenAbsent);
      expect(byKey('roster-vacation-31'), findsOneWidget);
    });

    testWidgets('teamafspraken: tikbare kaart met schaduw 4, crème vak van 40 '
        'met inkrand, titel 700 16', (tester) async {
      await _open(tester, roster: _fullRoster());
      expectLift(cardShadow(tester, byKey('roster-agreements')), 4);
      final tile = byKey('roster-agreements-tile');
      expect(tester.getSize(tile), const Size(40, 40));
      final box = tester.widget<Container>(tile).decoration! as BoxDecoration;
      expectInkBorder(box.border);
      final title = tester.widget<Text>(find.text('Afspraken')).style!;
      expect(title.fontSize, 16);
      expect(title.fontWeight, FontWeight.w700);
    });

    testWidgets('kleuren: geen rood, geen Tailwind-tinten, geen haarlijnen', (
      tester,
    ) async {
      await _open(tester, roster: _fullRoster());
      // De veger ziet de stickerkleuren wel (jouw rij, de gast, blessure).
      expect(
        colorsUnder(tester, byKey('team-screen')),
        containsAll(<Color>[
          AssistjeDesign.sun,
          AssistjeDesign.peach,
          AssistjeDesign.chosenAbsent,
        ]),
      );
      await walkScreen(
        tester,
        _scrollable,
        () => expectNoForbiddenColors(tester, byKey('team-screen')),
      );
    });

    testWidgets('lege selectie: Daan zegt het, één keer', (tester) async {
      await _open(
        tester,
        roster: RosterFixtures.roster(players: [], coaches: []),
        waitFor: 'roster-empty',
      );
      expect(
        inside(byKey('roster-empty'), find.byType(DaanBubble)),
        findsOneWidget,
      );
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(find.text('Nog geen spelers in het team.'), findsOneWidget);
    });

    testWidgets('fout: Daan met opnieuw proberen', (tester) async {
      await _open(tester, waitFor: 'roster-error');
      expect(
        inside(byKey('roster-error'), find.byType(DaanBubble)),
        findsOneWidget,
      );
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(byKey('roster-retry'), findsOneWidget);
    });

    testWidgets('HIG: tikvlakken, labels en contrast (390×844)', (
      tester,
    ) async {
      await _open(tester, roster: _fullRoster(), size: const Size(390, 844));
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
          roster: _fullRoster(),
          size: const Size(320, 568),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        for (final key in [
          'roster-player-15',
          'roster-player-16',
          'roster-player-31',
        ]) {
          await tester.scrollUntilVisible(
            byKey(key),
            200,
            scrollable: _scrollable,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('team (donker)', () {
    testWidgets('de oude vorm: 12 opzij, SectionCard, geen gele rij, '
        'grijs pijltje, gast in geel', (tester) async {
      await _open(tester, roster: _fullRoster(), dark: true);
      expect(tester.getRect(byKey('roster-agreements')).left, 12);
      expect(
        inside(byKey('roster-section-mid'), find.byType(SectionCard)),
        findsOneWidget,
      );
      expect(byKey('roster-player-mine'), findsNothing);
      expect(find.byType(YouTag), findsNothing);
      // Tussen Sam en jou gewoon een lijn.
      expect(
        inside(byKey('roster-section-mid'), find.byType(StickerDivider)),
        findsOneWidget,
      );
      final chevron = tester.widget<Icon>(
        inside(byKey('roster-player-14'), find.byType(Icon)).last,
      );
      expect(chevron.size, 16);
      final guest = tester.widget<StickerTag>(
        inside(byKey('roster-player-31'), find.byType(StickerTag)),
      );
      expect(guest.fill, AssistjeDesign.sun);
      expect(byKey('roster-agreements-tile'), findsOneWidget);
      expect(tester.getSize(byKey('roster-agreements-tile')).width, 36);
      final avatar = tester.widget<AppAvatar>(
        inside(byKey('roster-player-14'), find.byType(AppAvatar)),
      );
      expect(avatar.ring, isNull);
    });
  });
}
