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
import '../profile/profile_fixtures.dart';
import '../team/board_test_helpers.dart';
import 'absences_fixtures.dart';
import 'absences_screen_harness.dart';

// De afwezigheidsschermen (`/vacations`, `/standing-absences`) en de
// vakantiesheet in licht als stickers, in de stijl van de groep "Afwezig"
// op Profiel: geen eigen bord, wel de zes regels van het stickervel
// (`ontwerp/Main.dc.html`). Donker blijft zoals het was.

const _post = 'POST /teams/3/vacations';

/// Twee vakanties, zodat er een stippellijn tussen staat.
List<Map<String, dynamic>> _twoVacations() => [
  {
    'id': 5,
    'starts_on': '2026-12-20',
    'ends_on': '2027-01-03',
    'note': 'Wintersport',
  },
  {'id': 6, 'starts_on': '2027-07-10', 'ends_on': '2027-07-24', 'note': null},
];

/// Start ingelogd (team 3 met [features]) en opent [path] boven de agenda.
/// Met [size] op dat toestel (3×), met [textScale] grote tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  required String path,
  required String screenKey,
  Map<String, bool> features = const {
    'vacations': true,
    'standing_absences': true,
  },
  Map<String, dynamic>? profile,
  int profileStatus = 200,
  void Function(FakeHttpAdapter http)? setup,
  bool dark = false,
  Size? size,
  double textScale = 1,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [ApiFixtures.membership(features: features)],
    setup: (http) {
      http.on(
        absencesProfileRoute,
        profileStatus,
        profileStatus == 200
            ? (profile ?? ProfileFixtures.profile(vacations: _twoVacations()))
            : {'message': 'Kapot.'},
      );
      setup?.call(http);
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
  unawaited(container.read(routerProvider).push(path));
  await pumpUntilFound(tester, byKey(screenKey));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<(ProviderContainer, FakeHttpAdapter)> _vacations(
  WidgetTester tester, {
  Map<String, bool> features = const {'vacations': true},
  Map<String, dynamic>? profile,
  int profileStatus = 200,
  void Function(FakeHttpAdapter http)? setup,
  bool dark = false,
  Size? size,
  double textScale = 1,
}) => _open(
  tester,
  path: AppRoutes.vacations,
  screenKey: 'vacations-screen',
  features: features,
  profile: profile,
  profileStatus: profileStatus,
  setup: setup,
  dark: dark,
  size: size,
  textScale: textScale,
);

Future<(ProviderContainer, FakeHttpAdapter)> _standing(
  WidgetTester tester, {
  bool dark = false,
  Size? size,
  double textScale = 1,
}) => _open(
  tester,
  path: AppRoutes.standingAbsences,
  screenKey: 'standing-screen',
  features: const {'standing_absences': true},
  dark: dark,
  size: size,
  textScale: textScale,
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // Midden in beeld: bovenaan ligt de zwevende kop van de shell eroverheen.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Kiest in de datumkiezer achter [field] de voorgestelde datum (vandaag).
Future<void> _pickToday(WidgetTester tester, String field) async {
  await _tap(tester, byKey(field));
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Finder _scrollableOf(String screenKey) =>
    inside(byKey(screenKey), find.byType(Scrollable)).first;

void _expectCondLabel(WidgetTester tester, String text) {
  final style = tester.widget<Text>(find.text(text)).style!;
  expectCond(style);
  expect(style.fontSize, 12);
  expect(style.color, AssistjeDesign.ink);
}

void main() {
  setUpAll(loadBoardFonts);

  group('vakanties (licht)', () {
    testWidgets('18 van de kant; Daan legt het uit (één keer); de periodes '
        'in één platte kaart met een stippellijn ertussen', (tester) async {
      await _vacations(tester);
      final list = byKey('vacations-list');
      expect(tester.getRect(list).left, 18);
      expect(
        tester.getRect(byKey('vacations-screen')).right -
            tester.getRect(list).right,
        18,
      );
      expect(byKey('absences-intro'), findsOneWidget);
      expect(find.byType(DaanBubble), findsOneWidget);
      // De uitleg staat 14 boven de lijst.
      expect(
        tester.getRect(list).top -
            tester.getRect(byKey('absences-intro')).bottom,
        moreOrLessEquals(14),
      );

      expect(cardShadow(tester, list), isEmpty);
      expect(inside(list, find.byType(StickerDivider)), findsOneWidget);
      expect(inside(list, byKey('vacation-5')), findsOneWidget);
      expect(inside(list, byKey('vacation-6')), findsOneWidget);
      expect(
        inside(
          byKey('vacation-5'),
          find.byWidgetPredicate(
            (w) => w is Glyph && w.name == GlyphName.vacation,
          ),
        ),
        findsOneWidget,
      );
      final range = tester
          .widget<Text>(inside(byKey('vacation-5'), find.byType(Text)).first)
          .style!;
      expect(range.fontWeight, FontWeight.w700);
      expect(range.fontSize, 15);
    });

    testWidgets('weghalen is een stickerknop van 44 met schaduw 3; '
        'toevoegen de hoofdknop van 52', (tester) async {
      await _vacations(tester);
      final remove = byKey('vacation-remove-5');
      expect(tester.getSize(remove), const Size(44, 44));
      expect(
        find.ancestor(of: remove, matching: find.byType(StickerIconButton)),
        findsOneWidget,
      );
      final face =
          tester
                  .widget<AnimatedContainer>(
                    inside(remove, find.byType(AnimatedContainer)).first,
                  )
                  .decoration!
              as BoxDecoration;
      expectLift(face.boxShadow, 3);
      expectInkBorder(face.border);
      expect(tester.getSize(byKey('vacations-add')).height, 52);
      expect(tester.widget(byKey('vacations-add')), isA<PrimaryButton>());

      // Weghalen werkt nog: eerst bevestigen.
      await _tap(tester, remove);
      expect(byKey('vacation-remove-confirm'), findsOneWidget);
    });

    testWidgets('leeg: Daan zegt dat er niets gepland is, met de uitleg; '
        'geen tweede Daan', (tester) async {
      await _vacations(
        tester,
        profile: ProfileFixtures.profile(vacations: const []),
      );
      expect(
        inside(byKey('vacations-empty'), find.byType(DaanBubble)),
        findsOneWidget,
      );
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(byKey('absences-intro'), findsNothing);
      expect(find.text('Geen vakanties gepland.'), findsOneWidget);
      expect(
        find.textContaining('Toekomstige wedstrijden en trainingen'),
        findsOneWidget,
      );
      expect(byKey('vacations-add'), findsOneWidget);
    });

    testWidgets('feature uit: een crème paneel zonder schaduw, geen Daan', (
      tester,
    ) async {
      await _vacations(tester, features: const {'vacations': false});
      final notice = byKey('vacations-feature-off-notice');
      expect(inside(notice, find.byType(SettingsNotice)), findsOneWidget);
      final panel =
          tester
                  .widget<Container>(
                    inside(notice, byKey('settings-notice-panel')),
                  )
                  .decoration!
              as BoxDecoration;
      expectInkBorder(panel.border);
      expect(panel.boxShadow, isNull);
      expect(find.byType(DaanBubble), findsNothing);
      expect(byKey('vacations-add'), findsNothing);
      expect(byKey('vacation-remove-5'), findsOneWidget);
    });

    testWidgets('fout bij laden: alleen Daan met opnieuw proberen', (
      tester,
    ) async {
      await _vacations(tester, profileStatus: 500);
      await pumpUntilFound(tester, byKey('vacations-error'));
      await tester.pumpAndSettle();
      expect(
        inside(byKey('vacations-error'), find.byType(DaanBubble)),
        findsOneWidget,
      );
      expect(find.byType(DaanBubble), findsOneWidget);
    });

    testWidgets('kleuren: geen rood, geen Tailwind-tinten, geen haarlijnen', (
      tester,
    ) async {
      await _vacations(tester);
      await walkScreen(
        tester,
        _scrollableOf('vacations-screen'),
        () => expectNoForbiddenColors(tester, byKey('vacations-screen')),
      );
    });

    testWidgets('sheet: labels in de smalle hoofdletter, crème datumvelden '
        'met inkrand, een stippellijn, Opslaan 52 en Annuleren als witte '
        'stickerknop die sluit; geen Daan', (tester) async {
      await _vacations(tester);
      await _tap(tester, byKey('vacations-add'));
      final form = byKey('vacation-form');
      expect(form, findsOneWidget);
      _expectCondLabel(tester, 'VAN');
      _expectCondLabel(tester, 'TOT EN MET');
      _expectCondLabel(tester, 'NOTITIE (OPTIONEEL)');

      final faces = inside(form, byKey('vacation-date-face'));
      expect(faces, findsNWidgets(2));
      final face = tester.widget<Material>(faces.first);
      expect(face.color, const Color(0xFFFFFDF4));
      final shape = face.shape! as RoundedRectangleBorder;
      expect(shape.side.color, AssistjeDesign.ink);
      expect(shape.side.width, AssistjeDesign.stickerBorder);
      expect(shape.borderRadius, BorderRadius.circular(14));
      expect(tester.getSize(faces.first).height, greaterThanOrEqualTo(48));

      expect(inside(form, find.byType(StickerDivider)), findsOneWidget);
      expect(inside(form, find.byType(DaanBubble)), findsNothing);
      expect(tester.getSize(byKey('vacation-save')).height, 52);
      expect(inside(form, find.byType(TextButton)), findsNothing);
      final cancel = byKey('vacation-cancel');
      expect(tester.widget(cancel), isA<SecondaryButton>());
      expectNoForbiddenColors(tester, form);

      await _tap(tester, cancel);
      expect(form, findsNothing);
    });

    testWidgets('sheet: zonder datums een kleine fout in dangerText onder de '
        'velden; de rand blijft inkt', (tester) async {
      final (_, http) = await _vacations(tester);
      await _tap(tester, byKey('vacations-add'));
      await _tap(tester, byKey('vacation-save'));
      expect(http.requestsTo(_post), isEmpty);
      final error = tester.widget<Text>(
        inside(byKey('vacation-dates-error'), find.byType(Text)),
      );
      expect(error.style, SettingsHint.boardErrorStyle);
      final face = tester.widget<Material>(
        inside(byKey('vacation-form'), byKey('vacation-date-face')).first,
      );
      expect(
        (face.shape! as RoundedRectangleBorder).side.color,
        AssistjeDesign.ink,
      );
      expectNoForbiddenColors(tester, byKey('vacation-form'));
    });

    testWidgets('sheet: een veldfout (422) klein onder het veld', (
      tester,
    ) async {
      await _vacations(
        tester,
        setup: (http) => http.on(
          _post,
          422,
          AbsencesFixtures.validation('ends_on', 'Einddatum klopt niet.'),
        ),
      );
      await _tap(tester, byKey('vacations-add'));
      await _pickToday(tester, 'vacation-from');
      await _pickToday(tester, 'vacation-to');
      await _tap(tester, byKey('vacation-save'));
      final error = tester
          .widget<Text>(find.text('Einddatum klopt niet.'))
          .style!;
      expect(error.color, AssistjeDesign.dangerText);
      expect(error.fontSize, 13);
      expect(
        inside(byKey('vacation-form'), find.byType(DaanBubble)),
        findsNothing,
      );
    });

    testWidgets('sheet: een formulierfout (422 zonder veld) zegt Daan '
        'bovenin, één keer', (tester) async {
      await _vacations(
        tester,
        setup: (http) => http.on(_post, 422, AbsencesFixtures.noPlayer),
      );
      await _tap(tester, byKey('vacations-add'));
      await _pickToday(tester, 'vacation-from');
      await _pickToday(tester, 'vacation-to');
      await _tap(tester, byKey('vacation-save'));
      final form = byKey('vacation-form');
      final daan = inside(form, find.byType(DaanBubble));
      expect(daan, findsOneWidget);
      expect(inside(form, byKey('vacation-form-error')), findsOneWidget);
      expect(
        inside(
          byKey('vacation-form-error'),
          find.text('Geen spelersprofiel gekoppeld.'),
        ),
        findsOneWidget,
      );
      // Bovenaan de sheet, boven het eerste veld.
      expect(
        tester.getRect(daan).bottom,
        lessThan(tester.getRect(byKey('vacation-from')).top),
      );
    });

    testWidgets('HIG: tikvlakken, labels en contrast op het scherm en de '
        'sheet (390×844)', (tester) async {
      await _vacations(tester, size: const Size(390, 844));
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _tap(tester, byKey('vacations-add'));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    }, tags: 'a11y');

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE (320×568) met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        await _vacations(tester, size: const Size(320, 568), textScale: scale);
        expect(tester.takeException(), isNull);
        await walkScreen(
          tester,
          _scrollableOf('vacations-screen'),
          () => expect(tester.takeException(), isNull),
        );

        await _tap(tester, byKey('vacations-add'));
        expect(tester.takeException(), isNull);
        final cancel = byKey('vacation-cancel');
        await tester.ensureVisible(cancel);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(cancel);
        await tester.pumpAndSettle();
      });
    }
  });

  group('vaste afwezigheid (licht)', () {
    testWidgets('18 van de kant, Daan legt het uit, een platte kaart met '
        'schakelaars; de dag die aan staat is roze', (tester) async {
      await _standing(tester);
      final card = byKey('standing-card');
      expect(tester.getRect(card).left, 18);
      expect(byKey('absences-intro'), findsOneWidget);
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(cardShadow(tester, card), isEmpty);
      expect(inside(card, find.byType(StickerDivider)), findsOneWidget);

      final on = tester.widget<ListTile>(byKey('standing-day-2'));
      final off = tester.widget<ListTile>(byKey('standing-day-4'));
      expect(on.tileColor, AssistjeDesign.chosenAbsent);
      expect(off.tileColor, isNull);
      final title = (on.title! as Text).style!;
      expect(title.fontSize, 16);
      expect(title.fontWeight, FontWeight.w700);
      expect(title.color, AssistjeDesign.ink);
      expect(tester.widget(byKey('standing-switch-2')), isA<StickerSwitch>());
    });

    testWidgets('kleuren: geen rood, geen Tailwind-tinten, geen haarlijnen', (
      tester,
    ) async {
      await _standing(tester);
      expect(
        colorsUnder(tester, byKey('standing-screen')),
        contains(AssistjeDesign.chosenAbsent),
      );
      expectNoForbiddenColors(tester, byKey('standing-screen'));
    });

    testWidgets('HIG: tikvlakken, labels en contrast (390×844)', (
      tester,
    ) async {
      await _standing(tester, size: const Size(390, 844));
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
        await _standing(tester, size: const Size(320, 568), textScale: scale);
        expect(tester.takeException(), isNull);
        await walkScreen(
          tester,
          _scrollableOf('standing-screen'),
          () => expect(tester.takeException(), isNull),
        );
      });
    }
  });

  group('donker', () {
    testWidgets('vakanties: de oude vorm', (tester) async {
      await _vacations(tester, dark: true);
      expect(tester.getRect(byKey('vacation-5')).left, 12);
      expect(byKey('vacations-list'), findsNothing);
      expect(byKey('absences-intro'), findsNothing);
      expect(find.byType(DaanBubble), findsNothing);
      expect(
        find.textContaining('Toekomstige wedstrijden en trainingen'),
        findsOneWidget,
      );
      final remove = tester.widget<IconButton>(byKey('vacation-remove-5'));
      expect((remove.icon as Icon).color, StatusColors.red600);

      await _tap(tester, byKey('vacations-add'));
      expect(find.text('Van'), findsOneWidget);
      expect(find.text('VAN'), findsNothing);
      expect(byKey('vacation-date-face'), findsNothing);
      expect(byKey('vacation-form'), findsNothing);
      expect(find.widgetWithText(TextButton, 'Annuleren'), findsOneWidget);
      expect(tester.getSize(byKey('vacation-save')).height, 44);
    });

    testWidgets('vaste afwezigheid: de oude vorm', (tester) async {
      await _standing(tester, dark: true);
      expect(tester.getRect(byKey('standing-card')).left, 12);
      expect(byKey('absences-intro'), findsNothing);
      final on = tester.widget<ListTile>(byKey('standing-day-2'));
      expect(on.tileColor, isNull);
      expect((on.subtitle! as Text).style!.color, StatusColors.red600);
    });
  });
}
