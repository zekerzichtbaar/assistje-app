import 'dart:convert';

import 'package:assistje/app.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/onboarding/application/onboarding_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../../helpers/test_app.dart';
import '../player_management/pm_fixtures.dart';
import 'onboarding_fixtures.dart';

const _show = 'GET /teams/3/onboarding';

Finder _key(String key) => find.byKey(ValueKey(key));

/// De echte fonts (Figtree, Archivo), zodat de maten kloppen.
Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// De trainer van team 3 met open onboarding (al eens geland).
Map<String, dynamic> _trainer() =>
    ApiFixtures.membership(role: 'trainer', onboardingOpen: true);

/// Start ingelogd en opent "Aan de slag" (`/onboarding`) met [checklist].
Future<ProviderContainer> _open(
  WidgetTester tester, {
  Map<String, dynamic>? checklist,
  bool dark = false,
  Size size = const Size(600, 1400),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  final membership = _trainer();
  final backend = TestBackend(
    token: '12|abc',
    prefs: {
      ...introSeenPrefs([membership]),
      // Het bord zonder Daans eenmalige vraag (onboarding_source_test).
      OnboardingSource.askedKey(7, 3): true,
    },
  );
  await backend.init();
  backend.http
    ..on('GET /me', 200, ApiFixtures.meResponse(teams: [membership]))
    ..on('GET /teams/3/agenda', 200, ApiFixtures.emptyAgendaResponse())
    ..on(_show, 200, checklist ?? OnboardingFixtures.checklist())
    ..on('GET /teams/3/teamlink', 200, PmFixtures.teamLink());
  final container = ProviderContainer(
    overrides: backend.overrides,
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
  container.read(routerProvider).go(AppRoutes.onboarding);
  await pumpUntilFound(tester, _key('onboarding-screen'));
  await tester.pumpAndSettle();
  return container;
}

/// De schaduw van [card] (de [AppCard] zelf; licht: leeg = plat).
List<BoxShadow> _cardShadow(WidgetTester tester, Finder card) {
  final lift = tester.widget<AnimatedContainer>(
    find.descendant(of: card, matching: find.byType(AnimatedContainer)).first,
  );
  return (lift.decoration! as BoxDecoration).boxShadow ?? const [];
}

/// Het vlak van een [AppCard] (de [Material] met de vorm).
RoundedRectangleBorder _cardShape(WidgetTester tester, Finder card) =>
    tester
            .widget<Material>(
              find.descendant(of: card, matching: find.byType(Material)).first,
            )
            .shape!
        as RoundedRectangleBorder;

BoxDecoration _box(WidgetTester tester, Finder finder) =>
    tester.widget<Container>(finder).decoration! as BoxDecoration;

void _expectInkBorder(BoxDecoration box) {
  final border = box.border! as Border;
  expect(border.top.color, AssistjeDesign.ink);
  expect(border.top.width, AssistjeDesign.stickerBorder);
}

const _cardShadowOf4 = [
  BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, 4)),
];

void main() {
  setUpAll(_loadFonts);

  group('Aan de slag (licht)', () {
    testWidgets('18 van de kant; het team als kop met het logo als sticker '
        'en de naam in Archivo Black; Daan zegt de stand', (tester) async {
      await _open(tester);

      expect(tester.getRect(_key('onboarding-steps')).left, 18);
      expect(tester.getRect(_key('onboarding-next-match')).left, 18);

      final logo = _box(tester, _key('onboarding-team-logo'));
      expect(logo.color, Colors.white);
      expect(logo.borderRadius, BorderRadius.circular(18));
      _expectInkBorder(logo);
      expect(logo.boxShadow, isNull);
      expect(tester.getSize(_key('onboarding-team-logo')), const Size(68, 68));

      final name = tester.widget<Text>(_key('onboarding-team-name')).style!;
      expect(name.fontFamily, 'ArchivoBlack');
      expect(name.fontSize, 22);
      expect(find.text('Welkom bij'), findsOneWidget);

      // Eén Daan op het scherm: hij zegt hoe ver jullie zijn.
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(
        find.descendant(
          of: _key('onboarding-summary'),
          matching: find.text(
            'Nog 1 stap tot jullie eerste wedstrijd met de opkomst erbij.',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('sectiekoppen cond 14 in inkt; de stappen in één kaart '
        '(ronding 18, inkrand, geen schaduw) met stippellijnen', (
      tester,
    ) async {
      await _open(tester);

      for (final caption in ['EERSTE STAPPEN · 2 VAN 3', 'EERSTE WEDSTRIJD']) {
        final style = tester.widget<Text>(find.text(caption)).style!;
        expect(style.fontFamily, 'ArchivoNarrow');
        expect(style.fontSize, 14);
        expect(style.color, AssistjeDesign.ink);
      }
      // 7 van de kop tot de kaart.
      expect(
        tester.getRect(_key('onboarding-steps')).top -
            tester.getRect(find.text('EERSTE STAPPEN · 2 VAN 3')).bottom,
        moreOrLessEquals(7),
      );

      final steps = _key('onboarding-steps');
      expect(tester.widget<AppCard>(steps).radius, AssistjeDesign.cardRadius);
      final side = _cardShape(tester, steps).side;
      expect(side.color, AssistjeDesign.ink);
      expect(side.width, AssistjeDesign.stickerBorder);
      expect(_cardShadow(tester, steps), isEmpty);

      // Tussen de drie stappen twee stippellijnen, geen haarlijnen.
      expect(
        find.descendant(of: steps, matching: find.byType(StickerDivider)),
        findsNWidgets(2),
      );
      expect(
        find.descendant(
          of: steps,
          matching: find.byWidgetPredicate(
            (w) => w is Container && w.constraints?.maxHeight == 1,
          ),
        ),
        findsNothing,
      );
    });

    testWidgets('een stap: tekening in een crème vak met inkrand; gedaan '
        'veldgroen met een inkt-vinkje zonder schaduw; rij ≥ 54 met '
        'inkt-pijltje', (tester) async {
      await _open(tester);

      final tile = _box(tester, _key('onboarding-step-attendance-tile'));
      expect(tile.color, const Color(0xFFFFFDF4));
      expect(tile.borderRadius, BorderRadius.circular(12));
      _expectInkBorder(tile);
      expect(
        tester.getSize(_key('onboarding-step-attendance-tile')),
        const Size(40, 40),
      );

      final done = _box(
        tester,
        find.descendant(
          of: _key('onboarding-step-team-done'),
          matching: find.byType(Container),
        ),
      );
      expect(done.color, AssistjeDesign.grass);
      _expectInkBorder(done);
      expect(done.boxShadow, isNull);
      final check = tester.widget<Icon>(
        find.descendant(
          of: _key('onboarding-step-team-done'),
          matching: find.byType(Icon),
        ),
      );
      expect(check.icon, PhosphorIconsBold.check);
      expect(check.color, AssistjeDesign.ink);

      final open = _key('onboarding-step-team-open');
      expect(tester.getSize(open).height, greaterThanOrEqualTo(54));
      final chevron = tester.widget<Icon>(
        find.descendant(
          of: open,
          matching: find.byWidgetPredicate(
            (w) => w is Icon && w.icon == PhosphorIconsBold.caretRight,
          ),
        ),
      );
      expect(chevron.color, AssistjeDesign.ink);

      // Titels 700 16 in inkt.
      final title = tester.widget<Text>(find.text('Kijk wie er zijn'));
      expect(title.style!.fontWeight, FontWeight.w700);
      expect(title.style!.fontSize, 16);
      expect(title.style!.color, AssistjeDesign.ink);
      // De knop van de huidige stap is de stickerknop in de clubkleur.
      expect(
        tester.widget(_key('onboarding-step-attendance-cta')),
        isA<PrimaryButton>(),
      );
    });

    testWidgets('eerste wedstrijd: tikbare sticker, ronding 18, schaduw 4', (
      tester,
    ) async {
      await _open(tester);
      final match = _key('onboarding-next-match');
      expect(tester.widget<AppCard>(match).radius, AssistjeDesign.cardRadius);
      expect(tester.widget<AppCard>(match).onTap, isNotNull);
      expect(_cardShadow(tester, match), _cardShadowOf4);
      final title = tester.widget<Text>(find.text('Vogels 3 - Arnhemia 2'));
      expect(title.style!.fontWeight, FontWeight.w700);
      expect(title.style!.fontSize, 16);
    });

    testWidgets('Overslaan is een witte stickerknop ≥ 44, geen tekstknop', (
      tester,
    ) async {
      await _open(tester);
      final screen = _key('onboarding-screen');
      expect(
        find.descendant(of: screen, matching: find.byType(TextButton)),
        findsNothing,
      );
      expect(tester.widget(_key('onboarding-skip')), isA<SecondaryButton>());
      expect(
        tester.getSize(_key('onboarding-skip')).height,
        greaterThanOrEqualTo(44),
      );
      // Overslaan is de laatste regel, met de kaart erboven op 24.
      expect(
        tester.getRect(_key('onboarding-skip')).top -
            tester.getRect(_key('onboarding-next-match')).bottom,
        moreOrLessEquals(24),
      );
    });

    testWidgets('alles gedaan: "Naar de app" in de clubkleur, 52 hoog', (
      tester,
    ) async {
      await _open(
        tester,
        checklist: OnboardingFixtures.checklist(attendanceDone: true),
      );
      expect(tester.getSize(_key('onboarding-finish')).height, 52);
      expect(
        find.descendant(
          of: _key('onboarding-finish'),
          matching: find.byType(PrimaryButton),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _key('onboarding-summary'),
          matching: find.text('Alles staat. Jullie team draait.'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('voortgangskaart op de agenda: tikbaar met schaduw 4, '
        'tegel met inkrand, titel 700 16 en een inkt-pijltje', (tester) async {
      await pumpSignedIn(
        tester,
        teams: [_trainer()],
        setup: (http) => http.on(_show, 200, OnboardingFixtures.checklist()),
      );
      await tester.pumpAndSettle();

      final card = _key('onboarding-progress-card');
      expect(_cardShadow(tester, card), _cardShadowOf4);
      final tile = _box(tester, _key('onboarding-progress-tile'));
      _expectInkBorder(tile);
      expect(tile.color, const Color(0xFFFFFDF4));
      final title = tester.widget<Text>(_key('onboarding-progress-title'));
      expect(title.style!.fontWeight, FontWeight.w700);
      expect(title.style!.fontSize, 16);
      expect(title.style!.color, AssistjeDesign.ink);
      final chevron = tester.widget<PhosphorIcon>(
        _key('onboarding-progress-chevron'),
      );
      expect(chevron.color, AssistjeDesign.ink);
      // 14 tot de tabpills van de agenda.
      expect(
        tester.getRect(_key('agenda-tabs')).top - tester.getRect(card).bottom,
        moreOrLessEquals(14),
      );
    });

    testWidgets('HIG: tikvlakken, labels en contrast', (tester) async {
      await _open(tester, size: const Size(390, 844));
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
        await _open(tester, size: const Size(320, 568), textScale: scale);
        expect(tester.takeException(), isNull);
        for (final key in [
          'onboarding-step-attendance-cta',
          'onboarding-next-match',
          'onboarding-skip',
        ]) {
          await tester.ensureVisible(_key(key));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('Aan de slag: stap 1 en 2 doe je hier', () {
    /// Stap 1 (teamlink delen) of stap 2 (programma) is aan de beurt.
    Map<String, dynamic> current(String step) => OnboardingFixtures.checklist(
      teamDone: step != 'team',
      scheduleDone: false,
      scheduleRequest: 'available',
      withMatch: false,
    );

    for (final step in ['team', 'schedule']) {
      testWidgets('HIG ($step): tikvlakken, labels en contrast', (
        tester,
      ) async {
        await _open(
          tester,
          checklist: current(step),
          size: const Size(390, 844),
        );
        final handle = tester.ensureSemantics();
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      }, tags: 'a11y');
    }

    testWidgets('de deelknoppen zijn stickerknoppen ≥ 44, delen ≥ 52', (
      tester,
    ) async {
      await _open(
        tester,
        checklist: current('team'),
        size: const Size(390, 844),
      );
      for (final key in [
        'onboarding-invite-share',
        'onboarding-invite-copy',
        'onboarding-invite-qr',
      ]) {
        expect(
          tester.getSize(_key(key)).height,
          greaterThanOrEqualTo(44),
          reason: key,
        );
      }
      expect(
        tester.getSize(_key('onboarding-invite-share')).height,
        greaterThanOrEqualTo(52),
      );
    });

    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(320, 568), 3.12),
      (const Size(430, 932), 1.0),
      (const Size(430, 932), 3.12),
    ]) {
      testWidgets('${size.width.toInt()}×${size.height.toInt()} met tekst '
          '$scale×: niets loopt over', (tester) async {
        await _open(
          tester,
          checklist: current('team'),
          size: size,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        for (final key in [
          'onboarding-invite-share',
          'onboarding-invite-copy',
          'onboarding-invite-qr',
        ]) {
          await tester.ensureVisible(_key(key));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        await tester.pumpWidget(const SizedBox());
        await _open(
          tester,
          checklist: current('schedule'),
          size: size,
          textScale: scale,
        );
        for (final key in [
          'onboarding-schedule-link',
          'onboarding-schedule-request',
        ]) {
          await tester.ensureVisible(_key(key));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  });
}
