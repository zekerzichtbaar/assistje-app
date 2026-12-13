import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../team/board_test_helpers.dart';
import 'messages_fixtures.dart';

// Berichten (`/messages`, de schrijf-sheet met bevestiging, de tekst-sheet)
// in licht als stickers: geen eigen bord, wel de zes regels van het
// stickervel (`ontwerp/Main.dc.html`) en de instellingen als naaste familie.
// Donker blijft zoals het was.

const _index = 'GET /teams/3/messages';
const _store = 'POST /teams/3/messages';
const _settings = 'PATCH /teams/3/messages/settings';

final Map<String, dynamic> _trainer = ApiFixtures.membership(
  role: 'trainer',
  features: {'messages': true},
);

/// Verjaardag met eigen tekst, zodat het zon-gele labeltje er staat.
Map<String, dynamic> _overview({
  List<Map<String, dynamic>>? messages,
  bool empty = false,
  int spectators = 0,
}) {
  final overview = MessagesFixtures.overview(
    messages: messages,
    empty: empty,
    spectators: spectators,
  );
  final data = overview['data'] as Map<String, dynamic>;
  data['auto_settings'] = [
    MessagesFixtures.setting(titleTemplate: 'Hoera {name}!'),
    ...(data['auto_settings'] as List).skip(1),
  ];
  return overview;
}

/// Start ingelogd als trainer op `/messages`; met [size] op dat toestel
/// (3×), met [textScale] grote tekst, met [dark] in het donker.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? overview,
  bool dark = false,
  Size? size,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [_trainer],
    setup: (http) {
      http.on(_index, 200, overview ?? _overview());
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
  unawaited(container.read(routerProvider).push(AppRoutes.messages));
  await pumpUntilFound(tester, byKey('messages-screen'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder get _screen => byKey('messages-screen');
Finder get _sheet => find.byType(AppSheet).first;
Finder get _scroll => inside(_screen, find.byType(Scrollable)).first;

Future<void> _openCompose(WidgetTester tester) async {
  await _tap(tester, byKey('messages-compose'));
  expect(byKey('messages-compose-title'), findsOneWidget);
}

Future<void> _openTemplate(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    byKey('messages-setting-birthday'),
    200,
    scrollable: _scroll,
  );
  await _tap(tester, byKey('messages-setting-birthday'));
  expect(byKey('messages-template-title'), findsOneWidget);
}

Future<void> _closeSheet(WidgetTester tester) async {
  Navigator.of(tester.element(find.byType(AppSheet).last)).pop();
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester) async {
  await tester.enterText(byKey('messages-compose-title'), 'Bal mee');
  await tester.enterText(
    byKey('messages-compose-body'),
    'Iedereen een bal mee zaterdag.',
  );
  await tester.pumpAndSettle();
}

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

void main() {
  setUpAll(loadBoardFonts);

  group('scherm (licht)', () {
    testWidgets('18 van de kant, 14 ertussen; Daan één keer bovenaan, de '
        'hoofdknop 52', (tester) async {
      await _open(tester);
      final width = tester.getSize(_screen).width;
      final compose = tester.getRect(byKey('messages-compose-card'));
      final auto = tester.getRect(byKey('messages-auto-card'));
      final history = tester.getRect(byKey('messages-history-card'));
      final autoHistory = tester.getRect(byKey('messages-auto-history-card'));
      expect(compose.left, 18);
      expect(compose.right, moreOrLessEquals(width - 18));
      expect(auto.top - compose.bottom, moreOrLessEquals(14));
      expect(history.top - auto.bottom, moreOrLessEquals(14));
      expect(autoHistory.top - history.bottom, moreOrLessEquals(14));

      expect(_daans(_screen), 1);
      expect(
        inside(byKey('messages-compose-card'), byKey('messages-compose-daan')),
        findsOneWidget,
      );
      expect(
        tester.widget(byKey('messages-compose')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('messages-compose')).height, 52);
      expect(_tilts(tester, _screen), 0);
      await walkScreen(
        tester,
        _scroll,
        () => expectNoForbiddenColors(tester, _screen),
      );
    });

    testWidgets('automatische berichten: rijen met schakelaar in een platte '
        'kaart, eigen tekst zon-geel', (tester) async {
      await _open(tester);
      final card = byKey('messages-auto-card');
      expect(cardShadow(tester, card), isEmpty);
      _expectCardInk(tester, card);
      expect(inside(card, byKey('messages-setting-birthday')), findsOneWidget);
      expect(
        tester.widget(byKey('messages-toggle-birthday')),
        isA<StickerSwitch>(),
      );
      expect(inside(card, find.byType(StickerDivider)), findsNWidgets(2));
      expect(inside(card, find.byType(Divider)), findsNothing);
      final custom = tester.widget<SettingsTag>(
        byKey('messages-setting-custom-birthday'),
      );
      expect(custom.fill, AssistjeDesign.sun);
      expectCond(tester.widget<Text>(find.text('EIGEN TEKST')).style);
      // Rijen minstens 44 hoog.
      expect(
        tester.getSize(byKey('messages-setting-rsvp_late_cancel')).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('geschiedenis: met een link tikbaar (schaduw 4), de '
        'automatische pushes plat met een wit labeltje', (tester) async {
      await _open(tester);
      expectLift(cardShadow(tester, byKey('messages-history-card')), 4);
      _expectCardInk(tester, byKey('messages-history-card'));
      final auto = byKey('messages-auto-history-card');
      expect(cardShadow(tester, auto), isEmpty);
      _expectCardInk(tester, auto);
      final tag = tester.widget<SettingsTag>(
        inside(byKey('messages-auto-history-0'), find.byType(SettingsTag)),
      );
      expect(tag.fill, Colors.white);
    });

    testWidgets('geschiedenis zonder links: plat', (tester) async {
      await _open(
        tester,
        overview: _overview(messages: [MessagesFixtures.message(url: null)]),
      );
      expect(cardShadow(tester, byKey('messages-history-card')), isEmpty);
    });

    testWidgets('leeg: lege regels, Daan blijft één', (tester) async {
      await _open(tester, overview: _overview(empty: true));
      expect(byKey('messages-history-empty'), findsOneWidget);
      expect(byKey('messages-auto-history-empty'), findsOneWidget);
      expect(cardShadow(tester, byKey('messages-history-card')), isEmpty);
      expect(_daans(_screen), 1);
      await walkScreen(
        tester,
        _scroll,
        () => expectNoForbiddenColors(tester, _screen),
      );
    });

    testWidgets('403: Daan in de lege staat', (tester) async {
      await _open(
        tester,
        setup: (http) => http.on(_index, 403, {'message': 'Nee.'}),
      );
      expect(byKey('messages-forbidden'), findsOneWidget);
      expect(_daans(_screen), 1);
      expectNoForbiddenColors(tester, _screen);
    });
  });

  group('schrijf-sheet (licht)', () {
    testWidgets('labels cond, stippellijnen, toeschouwers als schakelrij, '
        'Versturen 52; geen Daan zonder fout', (tester) async {
      await _open(tester, overview: _overview(spectators: 4));
      await _openCompose(tester);
      final form = byKey('messages-compose-form');
      expect(inside(_sheet, form), findsOneWidget);
      expect(_daans(_sheet), 0);
      expectCond(tester.widget<Text>(find.text('TITEL')).style);
      expectCond(tester.widget<Text>(find.text('BERICHT')).style);
      expect(inside(form, find.byType(StickerDivider)), findsNWidgets(2));
      expect(
        find.ancestor(
          of: byKey('messages-compose-spectators'),
          matching: find.byType(SettingsToggleRow),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget(byKey('messages-compose-spectators')),
        isA<StickerSwitch>(),
      );
      expect(
        tester.widget(byKey('messages-compose-send')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('messages-compose-send')).height, 52);
      expect(
        tester.widget(byKey('messages-compose-cancel')),
        isA<SecondaryButton>(),
      );

      // Leeg versturen: veldfouten klein onder het veld, geen Daan.
      await _tap(tester, byKey('messages-compose-send'));
      final error = tester.widget<Text>(find.text('Vul een titel in.'));
      expect(error.style?.color, AssistjeDesign.dangerText);
      expect(_daans(_sheet), 0);
      expect(_tilts(tester, _sheet), 0);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('bevestigen: de bevestigsheet ligt bovenop, zonder rood', (
      tester,
    ) async {
      await _open(tester);
      await _openCompose(tester);
      await _fill(tester);
      await _tap(tester, byKey('messages-compose-send'));
      expect(byKey('messages-confirm-send'), findsOneWidget);
      expect(find.byType(AppSheet), findsNWidgets(2));
      expectNoForbiddenColors(tester, find.byType(AppSheet).last);
      expect(_daans(), 1);
    });

    testWidgets('een 403: Daan zegt het bovenin, één keer', (tester) async {
      await _open(
        tester,
        setup: (http) =>
            http.on(_store, 403, {'message': 'Niet in de demo, sorry.'}),
      );
      await _openCompose(tester);
      await _fill(tester);
      await _tap(tester, byKey('messages-compose-send'));
      await _tap(tester, byKey('messages-confirm-send'));
      expect(byKey('messages-compose-error'), findsOneWidget);
      expect(_daans(_sheet), 1);
      expect(
        tester.getRect(byKey('messages-compose-error')).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('TITEL')).top),
      );
      expectNoForbiddenColors(tester, _sheet);
    });
  });

  group('tekst-sheet (licht)', () {
    testWidgets('labels cond, placeholders als stickers van 44, Bewaren 52, '
        'terugdraaien als witte knop', (tester) async {
      await _open(tester);
      await _openTemplate(tester);
      final form = byKey('messages-template-form');
      expect(inside(_sheet, form), findsOneWidget);
      expect(_daans(_sheet), 0);
      expectCond(tester.widget<Text>(find.text('TITEL')).style);
      final token = byKey('messages-template-token-{name}');
      final face =
          tester
                  .widget<AnimatedContainer>(
                    inside(token, byKey('event-choice-face')),
                  )
                  .decoration!
              as BoxDecoration;
      expect(face.color, Colors.white);
      expectInkBorder(face.border);
      expectLift(face.boxShadow, 2);
      expect(tester.getSize(token).height, greaterThanOrEqualTo(44));
      expect(inside(form, find.byType(StickerDivider)), findsOneWidget);
      expect(
        tester.widget(byKey('messages-template-save')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('messages-template-save')).height, 52);
      expect(byKey('messages-template-reset'), findsNothing);

      await tester.enterText(byKey('messages-template-body'), 'Proost!');
      await tester.pumpAndSettle();
      expect(
        tester.widget(byKey('messages-template-reset')),
        isA<SecondaryButton>(),
      );
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('een fout: Daan zegt het bovenin, één keer', (tester) async {
      await _open(
        tester,
        setup: (http) => http.on(_settings, 500, {'message': 'Kapot.'}),
      );
      await _openTemplate(tester);
      await tester.enterText(byKey('messages-template-body'), 'Proost!');
      await tester.pumpAndSettle();
      await _tap(tester, byKey('messages-template-save'));
      expect(byKey('messages-template-error'), findsOneWidget);
      expect(_daans(_sheet), 1);
      expectNoForbiddenColors(tester, _sheet);
    });
  });

  group('maten', () {
    testWidgets('HIG 390×844: alles past', (tester) async {
      await _open(
        tester,
        overview: _overview(spectators: 4),
        size: const Size(390, 844),
      );
      expect(tester.takeException(), isNull);
      await _openCompose(tester);
      expect(tester.takeException(), isNull);
      await _closeSheet(tester);
      await _openTemplate(tester);
      expect(tester.takeException(), isNull);
    });

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE 320×568, $scale× tekst: scherm, beide sheets en de '
          'bevestiging lopen niet over', (tester) async {
        await _open(
          tester,
          overview: _overview(spectators: 4),
          size: const Size(320, 568),
          textScale: scale,
        );
        await walkScreen(
          tester,
          _scroll,
          () => expect(tester.takeException(), isNull),
        );

        await tester.drag(_scroll, const Offset(0, 8000));
        await tester.pumpAndSettle();
        await _openTemplate(tester);
        await tester.enterText(byKey('messages-template-body'), 'Proost!');
        await tester.pumpAndSettle();
        await walkScreen(
          tester,
          inside(_sheet, find.byType(Scrollable)).first,
          () => expect(tester.takeException(), isNull),
        );
        await _closeSheet(tester);

        await tester.drag(_scroll, const Offset(0, 8000));
        await tester.pumpAndSettle();
        await _openCompose(tester);
        await _fill(tester);
        final sheetScroll = inside(_sheet, find.byType(Scrollable)).first;
        await walkScreen(
          tester,
          sheetScroll,
          () => expect(tester.takeException(), isNull),
        );
        await _tap(tester, byKey('messages-compose-send'));
        expect(byKey('messages-confirm-send'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('donker = de oude vorm', () {
    testWidgets('SectionCard, oude schakelaar en knoppen, geen Daan', (
      tester,
    ) async {
      await _open(tester, overview: _overview(spectators: 4), dark: true);
      expect(
        find.ancestor(
          of: byKey('messages-setting-birthday'),
          matching: find.byType(SectionCard),
        ),
        findsOneWidget,
      );
      expect(tester.widget(byKey('messages-compose')), isA<PrimaryButton>());
      expect(find.byType(SettingsTag), findsNothing);
      expect(inside(_screen, find.byType(StickerDivider)), findsNothing);
      expect(find.byType(DaanBubble), findsNothing);

      await _openCompose(tester);
      expect(
        tester.widget(byKey('messages-compose-send')),
        isA<PrimaryButton>(),
      );
      expect(find.byType(SettingsToggleRow), findsNothing);
      expect(find.byType(SettingsFieldLabel), findsNothing);
      await _closeSheet(tester);

      await _openTemplate(tester);
      expect(
        tester.widget(byKey('messages-template-token-{name}')),
        isA<AppPill>(),
      );
      expect(
        tester.widget(byKey('messages-template-save')),
        isA<PrimaryButton>(),
      );
      expect(find.byType(DaanBubble), findsNothing);
    });
  });
}
