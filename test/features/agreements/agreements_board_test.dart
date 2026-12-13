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
import 'agreements_fixtures.dart';

// Afspraken (`/agreements`, intro-sheet, afspraak-sheet) in licht als
// stickers: geen eigen bord, wel de zes regels van het stickervel
// (`ontwerp/Main.dc.html`) en de instellingen als naaste familie. Donker
// blijft zoals het was.

const _index = 'GET /teams/3/agreements';

final Map<String, dynamic> _player = ApiFixtures.membership(
  features: {'agreements': true},
);
final Map<String, dynamic> _trainer = ApiFixtures.membership(
  role: 'trainer',
  features: {'agreements': true},
);

/// Start ingelogd op `/agreements`; met [size] op dat toestel (3×), met
/// [textScale] grote tekst, met [dark] in het donker.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  bool trainer = false,
  Map<String, dynamic>? overview,
  bool dark = false,
  Size? size,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [if (trainer) _trainer else _player],
    setup: (http) {
      http.on(
        _index,
        200,
        overview ?? AgreementsFixtures.overview(canManage: trainer),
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
  unawaited(container.read(routerProvider).push(AppRoutes.agreements));
  await pumpUntilFound(tester, byKey('agreements-screen'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder get _screen => byKey('agreements-screen');
Finder get _sheet => find.byType(AppSheet);

/// Eén actie: de ⋯-knop voert hem meteen uit.
Future<void> _openNewForm(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('shell-actions')));
  await tester.pumpAndSettle();
  expect(_sheet, findsOneWidget);
}

Future<void> _closeSheet(WidgetTester tester) async {
  Navigator.of(tester.element(_sheet)).pop();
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

/// Het vlak van een keuzesticker.
BoxDecoration _chip(WidgetTester tester, String key) =>
    tester
            .widget<AnimatedContainer>(
              inside(byKey(key), byKey('event-choice-face')),
            )
            .decoration!
        as BoxDecoration;

void main() {
  setUpAll(loadBoardFonts);

  group('scherm (licht)', () {
    testWidgets('lid: 18 van de kant, 14 ertussen; alles informeert, dus '
        'plat met inkrand en stippellijnen', (tester) async {
      await _open(tester);
      final width = tester.getSize(_screen).width;
      final intro = tester.getRect(byKey('agreements-intro'));
      final training = tester.getRect(byKey('agreements-group-training'));
      final money = tester.getRect(byKey('agreements-group-money'));
      expect(intro.left, 18);
      expect(intro.right, moreOrLessEquals(width - 18));
      expect(training.top - intro.bottom, moreOrLessEquals(14));
      expect(money.top - training.bottom, moreOrLessEquals(14));

      // Regel 2: niets tikbaar, dus geen schaduw.
      expect(cardShadow(tester, byKey('agreements-intro')), isEmpty);
      _expectCardInk(tester, byKey('agreements-intro'));
      final card = byKey('agreements-group-card-training');
      expect(cardShadow(tester, card), isEmpty);
      _expectCardInk(tester, card);
      expect(inside(card, find.byType(StickerDivider)), findsOneWidget);
      expect(inside(card, find.byType(Divider)), findsNothing);
      expect(byKey('agreements-intro-edit'), findsNothing);

      // Geen uitleg nodig: Daan zwijgt; niets scheef.
      expect(_daans(_screen), 0);
      expect(_tilts(tester, _screen), 0);
      expectNoForbiddenColors(tester, _screen);
    });

    testWidgets('trainer: rijen tikbaar (schaduw 4), intro wijzigen als '
        'stickerknop', (tester) async {
      await _open(tester, trainer: true);
      expectLift(
        cardShadow(tester, byKey('agreements-group-card-training')),
        4,
      );
      expect(cardShadow(tester, byKey('agreements-intro')), isEmpty);
      expect(
        tester.widget(
          find.ancestor(
            of: byKey('agreements-intro-edit'),
            matching: find.byType(StickerIconButton),
          ),
        ),
        isA<StickerIconButton>(),
      );
      expect(_daans(_screen), 0);
      expectNoForbiddenColors(tester, _screen);
    });

    testWidgets('trainer zonder intro: een witte stickerknop eronder', (
      tester,
    ) async {
      await _open(
        tester,
        trainer: true,
        overview: AgreementsFixtures.overview(canManage: true, intro: null),
      );
      expect(byKey('agreements-intro'), findsNothing);
      final add = byKey('agreements-intro-add');
      expect(tester.widget(add), isA<SecondaryButton>());
      expect(tester.getRect(add).left, 18);
      expectNoForbiddenColors(tester, _screen);
    });

    testWidgets('leeg: Daan in de lege staat, één keer', (tester) async {
      await _open(
        tester,
        trainer: true,
        overview: AgreementsFixtures.overview(
          canManage: true,
          empty: true,
          intro: null,
        ),
      );
      expect(byKey('agreements-empty'), findsOneWidget);
      expect(_daans(_screen), 1);
      expectNoForbiddenColors(tester, _screen);
    });
  });

  group('intro-sheet (licht)', () {
    testWidgets('Daan legt bovenin uit, Opslaan is 52', (tester) async {
      await _open(tester, trainer: true);
      await _tap(tester, byKey('agreements-intro-edit'));
      expect(_sheet, findsOneWidget);
      expect(_daans(_sheet), 1);
      final daan = tester.getRect(byKey('intro-form-daan'));
      final field = tester.getRect(byKey('intro-form-text'));
      expect(daan.bottom, lessThan(field.top));
      expect(
        tester.widget(byKey('intro-form-save')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('intro-form-save')).height, 52);
      expect(tester.widget(byKey('intro-form-cancel')), isA<SecondaryButton>());
      expect(_tilts(tester, _sheet), 0);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('een fout: Daan zegt hem in plaats van de uitleg', (
      tester,
    ) async {
      await _open(
        tester,
        trainer: true,
        setup: (http) => http.on('PATCH /teams/3/agreements/intro', 500, {
          'message': 'Kapot.',
        }),
      );
      await _tap(tester, byKey('agreements-intro-edit'));
      await _tap(tester, byKey('intro-form-save'));
      expect(byKey('intro-form-error'), findsOneWidget);
      expect(byKey('intro-form-daan'), findsNothing);
      expect(_daans(_sheet), 1);
      expectNoForbiddenColors(tester, _sheet);
    });
  });

  group('afspraak-sheet (licht)', () {
    testWidgets('labels cond, categorieën als stickers (gekozen zon en '
        'plat), veldfout klein onder het veld, Opslaan 52', (tester) async {
      final (_, http) = await _open(tester, trainer: true);
      await _openNewForm(tester);
      final form = byKey('agreement-form');
      expect(inside(_sheet, form), findsOneWidget);
      expectCond(tester.widget<Text>(find.text('WAAR GAAT HET OVER')).style);
      expectCond(tester.widget<Text>(find.text('DE AFSPRAAK')).style);

      final chosen = _chip(tester, 'agreement-form-category-training');
      expect(chosen.color, AssistjeDesign.sun);
      expectInkBorder(chosen.border);
      expect(chosen.boxShadow ?? const [], isEmpty);
      final other = _chip(tester, 'agreement-form-category-money');
      expect(other.color, Colors.white);
      expectLift(other.boxShadow, 2);
      expect(
        tester.getSize(byKey('agreement-form-category-money')).height,
        greaterThanOrEqualTo(44),
      );
      expect(inside(form, find.byType(StickerDivider)), findsOneWidget);

      // Geen uitleg nodig: geen Daan tot er een formulierfout is.
      expect(_daans(_sheet), 0);
      await _tap(tester, byKey('agreement-form-save'));
      final error = tester.widget<Text>(find.text('Vul de afspraak in.'));
      expect(error.style?.color, AssistjeDesign.dangerText);
      expect(_daans(_sheet), 0);
      expect(http.requestsTo('POST /teams/3/agreements'), isEmpty);

      expect(
        tester.widget(byKey('agreement-form-save')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('agreement-form-save')).height, 52);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('een 403: Daan zegt het bovenin, één keer', (tester) async {
      await _open(
        tester,
        trainer: true,
        setup: (http) => http.on('POST /teams/3/agreements', 403, {
          'message': 'Dit mag alleen de trainer.',
        }),
      );
      await _openNewForm(tester);
      await tester.enterText(byKey('agreement-form-title'), 'Op tijd');
      await _tap(tester, byKey('agreement-form-save'));
      expect(byKey('agreement-form-error'), findsOneWidget);
      expect(_daans(_sheet), 1);
      final daan = tester.getRect(byKey('agreement-form-error'));
      expect(
        daan.bottom,
        lessThanOrEqualTo(tester.getRect(find.text('WAAR GAAT HET OVER')).top),
      );
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('wijzigen: Verwijderen als dangerknop, geen rood vlak', (
      tester,
    ) async {
      await _open(tester, trainer: true);
      await _tap(tester, byKey('agreement-3'));
      expect(
        tester.widget(byKey('agreement-form-delete')),
        isA<DangerButton>(),
      );
      expect(byKey('agreement-form-cancel'), findsNothing);
      expectNoForbiddenColors(tester, _sheet);
    });
  });

  group('maten', () {
    testWidgets('HIG 390×844: alles past', (tester) async {
      await _open(tester, trainer: true, size: const Size(390, 844));
      expect(tester.takeException(), isNull);
      await _tap(tester, byKey('agreements-intro-edit'));
      expect(tester.takeException(), isNull);
      await _closeSheet(tester);
      await _openNewForm(tester);
      expect(tester.takeException(), isNull);
    });

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE 320×568, $scale× tekst: scherm en beide sheets lopen '
          'niet over', (tester) async {
        await _open(
          tester,
          trainer: true,
          size: const Size(320, 568),
          textScale: scale,
        );
        await walkScreen(
          tester,
          inside(_screen, find.byType(Scrollable)).first,
          () => expect(tester.takeException(), isNull),
        );
        await tester.drag(
          inside(_screen, find.byType(Scrollable)).first,
          const Offset(0, 4000),
        );
        await tester.pumpAndSettle();

        await _tap(tester, byKey('agreements-intro-edit'));
        await walkScreen(
          tester,
          inside(_sheet, find.byType(Scrollable)).first,
          () => expect(tester.takeException(), isNull),
        );
        await _closeSheet(tester);

        await _openNewForm(tester);
        await walkScreen(
          tester,
          inside(_sheet, find.byType(Scrollable)).first,
          () => expect(tester.takeException(), isNull),
        );
        await _closeSheet(tester);

        await _tap(tester, byKey('agreement-1'));
        await walkScreen(
          tester,
          inside(_sheet, find.byType(Scrollable)).first,
          () => expect(tester.takeException(), isNull),
        );
      });
    }
  });

  group('donker = de oude vorm', () {
    testWidgets('SectionCard, IconButton, PrimaryButton, geen Daan', (
      tester,
    ) async {
      await _open(tester, trainer: true, dark: true);
      expect(
        find.ancestor(
          of: byKey('agreement-3'),
          matching: find.byType(SectionCard),
        ),
        findsOneWidget,
      );
      expect(byKey('agreements-group-card-training'), findsNothing);
      expect(tester.widget(byKey('agreements-intro-edit')), isA<IconButton>());
      expect(
        inside(byKey('agreements-intro'), find.byType(StickerIconButton)),
        findsNothing,
      );

      await _tap(tester, byKey('agreements-intro-edit'));
      expect(tester.widget(byKey('intro-form-save')), isA<PrimaryButton>());
      expect(tester.widget(byKey('intro-form-cancel')), isA<TextButton>());
      expect(find.byType(DaanBubble), findsNothing);
      await _closeSheet(tester);

      await _openNewForm(tester);
      expect(tester.widget(byKey('agreement-form-save')), isA<PrimaryButton>());
      expect(
        tester.widget(byKey('agreement-form-category-training')),
        isA<AppPill>(),
      );
      expect(find.byType(SettingsFieldLabel), findsNothing);
      expect(find.byType(DaanBubble), findsNothing);
    });

    testWidgets('trainer zonder intro: de omlijnde knop', (tester) async {
      await _open(
        tester,
        trainer: true,
        dark: true,
        overview: AgreementsFixtures.overview(canManage: true, intro: null),
      );
      expect(
        tester.widget(byKey('agreements-intro-add')),
        isA<OutlinedButton>(),
      );
    });
  });
}
