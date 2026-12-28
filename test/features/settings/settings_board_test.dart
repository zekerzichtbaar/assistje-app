import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/sticker_chevron.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/profile/presentation/widgets/settings_group.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/flat_card.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'settings_fixtures.dart';

const _index = 'GET /teams/3/settings';

Finder _key(String key) => find.byKey(ValueKey(key));

/// Start ingelogd als trainer van team 3 op `/settings` (licht) en opent
/// daar Team (met [team] `false`: op de lijst blijven).
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? settings,
  Map<String, dynamic>? membership,
  void Function(FakeHttpAdapter http)? setup,
  bool team = true,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership ?? SettingsFixtures.trainerMembership()],
    setup: (http) {
      http.on(_index, 200, SettingsFixtures.response(settings));
      setup?.call(http);
    },
  );
  container.read(routerProvider).go(AppRoutes.settings);
  await pumpUntilFound(tester, _key('settings-sections'));
  await tester.pumpAndSettle();
  if (team) {
    await _tap(tester, _key('settings-row-team'));
    await pumpUntilFound(tester, _key('settings-team-card'));
    await tester.pumpAndSettle();
  }
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // Midden in beeld: bovenaan ligt de zwevende kop van de shell eroverheen.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

const _tabs = {
  'Team': 'team',
  'Seizoenen': 'season',
  'Deadlines': 'rsvp',
  'Functies': 'features',
  'Diensten': 'types',
};

/// Terug naar de lijst en [label] aantikken.
Future<void> _tab(WidgetTester tester, String label) async {
  if (_key('settings-sections').evaluate().isEmpty) {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }
  await _tap(tester, _key('settings-row-${_tabs[label]}'));
}

BoxDecoration _faceOf(WidgetTester tester, Finder tile, String faceKey) =>
    tester
            .widget<AnimatedContainer>(
              find.descendant(of: tile, matching: _key(faceKey)),
            )
            .decoration!
        as BoxDecoration;

void _expectInkBorder(BoxDecoration box) {
  final border = box.border! as Border;
  expect(border.top.color, AssistjeDesign.ink);
  expect(border.top.width, AssistjeDesign.stickerBorder);
}

void main() {
  group('teaminstellingen (licht)', () {
    testWidgets('lijst: vijf rijen als op Profiel, een tekening per rij, de '
        'bezem bij Diensten', (tester) async {
      await _open(tester, team: false);
      final glyphs = {
        'team': GlyphName.team,
        'rsvp': GlyphName.timer,
        'features': GlyphName.wrench,
        'types': GlyphName.broom,
        'season': GlyphName.agenda,
      };
      for (final MapEntry(key: name, value: glyph) in glyphs.entries) {
        final row = _key('settings-row-$name');
        expect(tester.widget<SettingsRow>(row).onTap, isNotNull, reason: name);
        final drawn = tester.widget<Glyph>(
          find.descendant(of: row, matching: find.byType(Glyph)),
        );
        expect(drawn.name, glyph, reason: name);
        expect(drawn.size, 26, reason: name);
        expect(tester.getSize(row).height, greaterThanOrEqualTo(54));
      }
      // Tussen de rijen een stippellijn, van rand tot rand.
      expect(
        find.descendant(
          of: _key('settings-sections'),
          matching: find.byType(StickerDivider),
        ),
        findsNWidgets(4),
      );
    });

    testWidgets('18 van de kant, 14 tussen de blokken', (tester) async {
      await _open(tester, team: false);
      final list = tester.getRect(_key('settings-sections'));
      expect(list.left, 18);
      await _tab(tester, 'Team');
      final team = tester.getRect(_key('settings-team-card'));
      expect(team.left, 18);
      // Het team heeft een webadres: "Op je laptop" ligt onder het team.
      final web = tester.getRect(_key('settings-web-card'));
      expect(web.top - team.bottom, moreOrLessEquals(14));
      final ical = tester.getRect(_key('settings-ical-card'));
      expect(ical.top - web.bottom, moreOrLessEquals(14));
    });

    testWidgets('sectiekop cond 14 in inkt; kaart met velden zonder schaduw', (
      tester,
    ) async {
      await _open(tester);
      final card = _key('settings-team-card');
      final title = tester.widget<Text>(
        find.descendant(of: card, matching: find.text('TEAM')),
      );
      expect(title.style!.fontFamily, 'ArchivoNarrow');
      expect(title.style!.fontSize, 14);
      expect(title.style!.color, AssistjeDesign.ink);
      expect(
        find.descendant(of: card, matching: find.byType(SectionCard)),
        findsNothing,
      );
      expectFlatCard(tester, card);
      expectFlatCard(tester, _key('settings-ical-card'));
      // Wel de inkrand van een sticker.
      final face = tester.widget<Material>(
        find
            .descendant(
              of: find.descendant(of: card, matching: find.byType(AppCard)),
              matching: find.byType(Material),
            )
            .first,
      );
      final side = (face.shape! as RoundedRectangleBorder).side;
      expect(side.color, AssistjeDesign.ink);
      expect(side.width, AssistjeDesign.stickerBorder);
    });

    testWidgets('labels cond 12 in inkt, 6 boven het veld; stippellijnen '
        'tussen de delen', (tester) async {
      await _open(tester);
      final label = find.text('TEAMNAAM');
      final style = tester.widget<Text>(label).style!;
      expect(style.fontFamily, 'ArchivoNarrow');
      expect(style.fontSize, 12);
      expect(style.color, AssistjeDesign.ink);
      expect(
        tester.getRect(_key('settings-team-name')).top -
            tester.getRect(label).bottom,
        moreOrLessEquals(6),
      );
      // Logo | naam | kleur | opstelling.
      expect(
        find.descendant(
          of: _key('settings-team-card'),
          matching: find.byType(StickerDivider),
        ),
        findsNWidgets(3),
      );
      // Opslaan in de clubkleur, 52 hoog.
      expect(tester.getSize(_key('settings-team-save')).height, 52);
    });

    testWidgets('veldfout klein onder het veld in dangerText 600', (
      tester,
    ) async {
      await _open(tester);
      await tester.enterText(_key('settings-team-name'), '');
      await _tap(tester, _key('settings-team-save'));
      final error = tester.widget<Text>(find.text('Vul een teamnaam in.'));
      expect(error.style!.color, AssistjeDesign.dangerText);
      expect(error.style!.fontWeight, FontWeight.w600);
      expect(error.style!.fontSize, 13);
    });

    testWidgets('logo wit met inkrand; kleurvoorbeeld zonder schaduw; '
        'tot-de-rand crème met inkrand', (tester) async {
      await _open(
        tester,
        settings: SettingsFixtures.settings(
          team: SettingsFixtures.team(logoUrl: 'https://assistje.nl/logo.png'),
        ),
      );
      final logo =
          tester.widget<Container>(_key('settings-logo-preview')).decoration!
              as BoxDecoration;
      expect(logo.color, Colors.white);
      expect(logo.borderRadius, BorderRadius.circular(14));
      _expectInkBorder(logo);
      expect(logo.boxShadow, isNull);

      // Dicht: een vlakje in de clubkleur met inkrand, zonder schaduw.
      final swatch =
          tester.widget<Container>(_key('settings-color-swatch')).decoration!
              as BoxDecoration;
      _expectInkBorder(swatch);
      expect(swatch.boxShadow, isNull);
      expect(swatch.color, const Color(0xFF006837));
      expect(tester.getSize(_key('settings-color-swatch')), const Size(44, 44));

      await _tap(tester, _key('settings-color-row'));
      final preview =
          tester.widget<Container>(_key('settings-color-preview')).decoration!
              as BoxDecoration;
      _expectInkBorder(preview);
      expect(preview.boxShadow, isNull);

      final inset = find.ancestor(
        of: _key('settings-logo-fills'),
        matching: _key('settings-toggle-inset'),
      );
      final box = tester.widget<Container>(inset).decoration! as BoxDecoration;
      expect(box.color, AssistjeTokens.of(tester.element(inset)).raised);
      expect(box.color, const Color(0xFFFFFEFA));
      _expectInkBorder(box);
      expect(box.boxShadow, isNull);
      final title = tester.widget<Text>(find.text('Logo tot de rand'));
      expect(title.style!.fontSize, 15);
      expect(title.style!.fontWeight, FontWeight.w700);
      expect(
        find.descendant(of: inset, matching: find.byType(StickerSwitch)),
        findsOneWidget,
      );
    });

    testWidgets('agenda-links: stickerknoppen van 44 met schaduw, '
        'stippellijn boven elke link', (tester) async {
      await _open(tester);
      for (final key in [
        'settings-ical-copy-events',
        'settings-ical-share-events',
        'settings-ical-copy-trainings',
      ]) {
        expect(
          find.ancestor(
            of: _key(key),
            matching: find.byType(StickerIconButton),
          ),
          findsOneWidget,
          reason: key,
        );
        expect(tester.getSize(_key(key)), const Size(44, 44), reason: key);
      }
      final ical = _key('settings-ical-card');
      expect(
        find.descendant(of: ical, matching: find.byType(IconButton)),
        findsNothing,
      );
      expect(
        find.descendant(of: ical, matching: find.byType(StickerDivider)),
        findsNWidgets(2),
      );
    });

    testWidgets('Functies: rijen 700 16 met StickerSwitch, stippellijnen, '
        'sub-instelling crème met inkrand', (tester) async {
      await _open(tester);
      await _tab(tester, 'Functies');
      final geld = _key('settings-category-Geld');
      final title = tester.widget<Text>(
        find.descendant(of: geld, matching: find.text('Boetepot')),
      );
      expect(title.style!.fontSize, 16);
      expect(title.style!.fontWeight, FontWeight.w700);
      expect(title.style!.color, AssistjeDesign.ink);
      final detail = tester.widget<Text>(
        find.descendant(
          of: geld,
          matching: find.text('Boetes bijhouden en innen.'),
        ),
      );
      expect(detail.style!.fontSize, 13);
      expectFlatCard(tester, geld);
      expect(
        find.descendant(of: geld, matching: find.byType(StickerSwitch)),
        findsNWidgets(3),
      );
      final inset = find.ancestor(
        of: _key('settings-staff-in-fines'),
        matching: _key('settings-toggle-inset'),
      );
      final box = tester.widget<Container>(inset).decoration! as BoxDecoration;
      _expectInkBorder(box);
      expect(box.color, const Color(0xFFFFFEFA));
      // Gastspelers: rijen gescheiden door een stippellijn.
      expect(
        find.descendant(
          of: _key('settings-guests'),
          matching: find.byType(StickerDivider),
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('Functies: "Bij de 0" crème met inkrand, geen grijs', (
      tester,
    ) async {
      await _open(
        tester,
        settings: SettingsFixtures.settings(
          guests: {
            'attendance': 'training',
            'in_fines': false,
            'in_stats': true,
            'staff_in_fines': true,
            'clean_sheet_fines_to': 'sideline',
          },
        ),
      );
      await _tab(tester, 'Functies');
      final box =
          tester.widget<Container>(_key('settings-clean-sheet')).decoration!
              as BoxDecoration;
      expect(box.color, const Color(0xFFFFFEFA));
      _expectInkBorder(box);
      expect(box.boxShadow, isNull);
    });

    testWidgets('Deadlines: per type drie keuzes als pillen, samen op het '
        'scherm, ook bij grote tekst', (tester) async {
      await _open(tester);
      await _tab(tester, 'Deadlines');
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final type in ['match', 'training']) {
        final card = tester.getRect(_key('settings-rsvp-$type'));
        for (final mode in ['relative', 'days', 'weekly']) {
          final pill = _key('settings-rsvp-$type-$mode');
          expect(tester.widget(pill), isA<StickerChoicePill>());
          expect(tester.getRect(pill).right, lessThanOrEqualTo(card.right));
        }
      }
    });

    testWidgets('Deadlines: Daan legt uit wat er na de deadline gebeurt; '
        'één Daan op de tab', (tester) async {
      await _open(tester);
      await _tab(tester, 'Deadlines');
      final after = _key('settings-rsvp-after');
      expect(tester.widget(after), isA<SettingsDaan>());
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(
        find.descendant(of: after, matching: find.text('Na de deadline')),
        findsOneWidget,
      );
      expect(tester.getSize(_key('settings-rsvp-save')).height, 52);
      expectFlatCard(tester, _key('settings-rsvp-match'));
    });

    testWidgets('Seizoen: rijen als op Profiel, afgesloten als labeltje, '
        'de link naar /seasons tikbaar, plat met inkrand', (tester) async {
      await _open(
        tester,
        settings: SettingsFixtures.settings(
          period: {
            'mode': 'dates',
            'season_label': '2026/2027',
            'season_starts_on': '2026-08-01',
            'season_ends_on': '2027-07-31',
            'season_expired': true,
            'season_match_count': 22,
            'closed_season': null,
            'periods': [
              {
                'id': 5,
                'name': 'Periode 1',
                'starts_on': '2026-08-01',
                'ends_on': '2026-11-30',
                'target_matches': 8,
                'is_closed': true,
                'played_matches': 8,
                'award_count': 2,
              },
            ],
          },
        ),
      );
      await _tab(tester, 'Seizoenen');

      final label = tester.widget<Text>(_key('settings-season-label'));
      expect(label.style!.fontSize, 16);
      expect(label.style!.fontWeight, FontWeight.w700);

      // Verlopen: perzik met inkrand, geen amber en geen schaduw.
      final warning = tester.widget<Container>(
        find.descendant(
          of: _key('settings-season-expired'),
          matching: _key('settings-notice-panel'),
        ),
      );
      final box = warning.decoration! as BoxDecoration;
      expect(box.color, AssistjeDesign.peach);
      _expectInkBorder(box);
      expect(box.boxShadow, isNull);

      final tag = tester.widget<Container>(
        find
            .descendant(
              of: _key('settings-period-closed-5'),
              matching: find.byType(Container),
            )
            .first,
      );
      _expectInkBorder(tag.decoration! as BoxDecoration);
      expect(find.text('AFGESLOTEN'), findsOneWidget);

      final link = _key('settings-open-seasons');
      expectFlatCard(tester, link, tappable: true);
      expect(tester.getSize(link).height, greaterThanOrEqualTo(54));
      expect(
        find.descendant(of: link, matching: find.byType(Glyph)),
        findsOneWidget,
      );
    });

    testWidgets('alleen-lezen: crème paneel met inkrand, geen Daan', (
      tester,
    ) async {
      await _open(
        tester,
        membership: SettingsFixtures.trainerMembership(demo: true),
      );
      final panel = tester.widget<Container>(
        find.descendant(
          of: _key('settings-read-only'),
          matching: _key('settings-notice-panel'),
        ),
      );
      final box = panel.decoration! as BoxDecoration;
      expect(box.color, const Color(0xFFFFFEFA));
      _expectInkBorder(box);
      expect(box.boxShadow, isNull);
      expect(find.byType(DaanBubble), findsNothing);

      // De diensttypes liggen plat en zijn niet tikbaar: je kunt ze niet
      // wijzigen.
      await _tab(tester, 'Diensten');
      expectFlatCard(tester, _key('settings-duty-list'));
      expect(tester.widget<TapInk>(_key('settings-duty-12')).onTap, isNull);
    });

    testWidgets('Diensten: lijst plat met inkrand, tekening in een crème '
        'vak, soorten als labeltjes, geen prullenbak in de rij', (
      tester,
    ) async {
      await _open(tester);
      await _tab(tester, 'Diensten');
      // De kaart ligt plat; de rijen zelf zijn tikbaar (wijzigen).
      expectFlatCard(tester, _key('settings-duty-list'));
      final row = _key('settings-duty-12');
      expect(tester.widget<TapInk>(row).onTap, isNotNull);
      final glyph =
          tester.widget<Container>(_key('settings-duty-glyph-12')).decoration!
              as BoxDecoration;
      _expectInkBorder(glyph);
      expect(glyph.color, const Color(0xFFFFFEFA));
      final name = tester.widget<Text>(
        find.descendant(of: row, matching: find.text('Wassen')),
      );
      expect(name.style!.fontSize, 16);
      expect(name.style!.fontWeight, FontWeight.w700);
      for (final label in ['INDIVIDUEEL', 'BIJ WEDSTRIJD', 'AUTO']) {
        expect(
          find.descendant(of: row, matching: find.text(label)),
          findsOneWidget,
          reason: label,
        );
      }
      final auto = tester.widget<SettingsTag>(
        find.ancestor(
          of: find.text('AUTO'),
          matching: find.byType(SettingsTag),
        ),
      );
      expect(auto.fill, AssistjeDesign.chosenPresent);
      // Scherm 10: geen prullenbak in de rij; verwijderen staat in het venster.
      expect(
        find.descendant(of: row, matching: find.byType(StickerIconButton)),
        findsNothing,
      );
      // R6: tikken opent het soort, dus de rij heeft het gedeelde pijltje.
      expect(
        find.descendant(
          of: _key('settings-duty-12'),
          matching: find.byType(StickerChevron),
        ),
        findsOneWidget,
      );
    });

    testWidgets('dienstsoort-sheet: labels cond, stippellijnen tussen de '
        'delen, icoontegels als stickers, Opslaan 52, geen Daan', (
      tester,
    ) async {
      await _open(tester);
      await _tab(tester, 'Diensten');
      await _tap(tester, _key('settings-duty-12'));
      final form = _key('settings-duty-form');
      expect(form, findsOneWidget);

      final label = tester.widget<Text>(find.text('NAAM'));
      expect(label.style!.fontFamily, 'ArchivoNarrow');
      expect(label.style!.fontSize, 12);
      expect(label.style!.color, AssistjeDesign.ink);
      expect(find.text('ALS DE INGEDEELDE ZICH AFMELDT'), findsOneWidget);
      // Naam | icoon | type | wanneer | beurt | wie | gasten.
      expect(
        find.descendant(of: form, matching: find.byType(StickerDivider)),
        findsNWidgets(6),
      );
      expect(find.byType(DaanBubble), findsNothing);

      final chosen = _faceOf(
        tester,
        _key('settings-duty-icon-TShirt'),
        'settings-duty-icon-face',
      );
      expect(chosen.color, AssistjeDesign.sun);
      expect(chosen.boxShadow, isEmpty);
      _expectInkBorder(chosen);
      final other = _faceOf(
        tester,
        _key('settings-duty-icon-Car'),
        'settings-duty-icon-face',
      );
      expect(other.color, Colors.white);
      expect(other.boxShadow, [
        const BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, 1)),
      ]);
      expect(
        tester.getSize(_key('settings-duty-icon-Car')),
        const Size(44, 44),
      );

      // De gekozen soort is zon-geel, de andere wit met schaduw.
      expect(
        _faceOf(
          tester,
          _key('settings-duty-mode-individual'),
          'settings-option-face',
        ).color,
        AssistjeDesign.sun,
      );
      expect(
        _faceOf(
          tester,
          _key('settings-duty-mode-group'),
          'settings-option-face',
        ).boxShadow,
        hasLength(1),
      );
      expect(tester.getSize(_key('settings-duty-submit')).height, 52);
    });

    testWidgets('dienstsoort-sheet: een serverfout zegt Daan bovenin, '
        'een naamfout staat klein onder het veld', (tester) async {
      final (_, http) = await _open(
        tester,
        setup: (http) => http.on('PATCH /teams/3/settings/duty-types/12', 500, {
          'message': 'Kapot.',
        }),
      );
      await _tab(tester, 'Diensten');
      await _tap(tester, _key('settings-duty-12'));
      await _tap(tester, _key('settings-duty-submit'));

      final daan = _key('settings-duty-form-error');
      expect(daan, findsOneWidget);
      expect(
        find.descendant(of: daan, matching: find.text('Kapot.')),
        findsOneWidget,
      );
      // Bovenin: boven het eerste label.
      expect(
        tester.getRect(daan).bottom,
        lessThan(tester.getRect(find.text('NAAM')).top),
      );
      expect(
        find.descendant(
          of: _key('settings-duty-form'),
          matching: find.byType(DaanBubble),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      http.on('PATCH /teams/3/settings/duty-types/12', 422, {
        'message': 'Ongeldig.',
        'errors': {
          'name': ['Deze naam bestaat al.'],
        },
      });
      await _tap(tester, _key('settings-duty-submit'));
      expect(_key('settings-duty-form-error'), findsNothing);
      final error = tester.widget<Text>(find.text('Deze naam bestaat al.'));
      expect(error.style!.color, AssistjeDesign.dangerText);
      expect(error.style!.fontWeight, FontWeight.w600);
    });
  });
}
