import 'dart:convert';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'seasons_fixtures.dart';

const _index = 'GET /teams/3/seasons';
const _cream = Color(0xFFFFFDF4);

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

/// Start ingelogd als trainer van team 3 en opent `/seasons`; met [size]
/// op een ander toestel, met [textScale] grotere tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? data,
  void Function(FakeHttpAdapter http)? setup,
  bool dark = false,
  Size? size,
  double textScale = 1,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [SeasonsFixtures.trainerMembership()],
    setup: (http) {
      http.on(_index, 200, SeasonsFixtures.response(data));
      setup?.call(http);
    },
  );
  if (size != null) tester.view.physicalSize = size * 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  container.read(routerProvider).go(AppRoutes.seasons);
  await pumpUntilFound(tester, _key('seasons-current-card'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // Midden in beeld: bovenaan ligt de zwevende kop van de shell eroverheen.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

BoxDecoration _tagBox(WidgetTester tester, Finder tag) =>
    tester
            .widget<Container>(
              find.descendant(of: tag, matching: find.byType(Container)).first,
            )
            .decoration!
        as BoxDecoration;

void _expectInkBorder(BoxDecoration box) {
  final border = box.border! as Border;
  expect(border.top.color, AssistjeDesign.ink);
  expect(border.top.width, AssistjeDesign.stickerBorder);
}

/// Het vlak van een [StickerIconButton] rond het tikvlak [tap].
BoxDecoration _iconButtonFace(WidgetTester tester, Finder tap) =>
    tester
            .widget<AnimatedContainer>(
              find
                  .descendant(of: tap, matching: find.byType(AnimatedContainer))
                  .first,
            )
            .decoration!
        as BoxDecoration;

void _expectCondLabel(WidgetTester tester, String text) {
  final style = tester.widget<Text>(find.text(text)).style!;
  expect(style.fontFamily, 'ArchivoNarrow');
  expect(style.fontSize, 12);
  expect(style.color, AssistjeDesign.ink);
}

void main() {
  setUpAll(_loadFonts);

  group('seizoenen (licht)', () {
    testWidgets('18 van de kant, 14 tussen de blokken', (tester) async {
      await _open(tester);
      final current = tester.getRect(_key('seasons-current-card'));
      final mode = tester.getRect(_key('seasons-mode-card'));
      expect(current.left, 18);
      expect(mode.left, 18);
      expect(mode.top - current.bottom, moreOrLessEquals(14));
      final split = tester.getRect(_key('seasons-split-card'));
      expect(split.top - mode.bottom, moreOrLessEquals(14));
    });

    testWidgets('lopend seizoen: lage kop zonder knop; Bewerken is een '
        'stickerknop van 44 in de kaart; seizoen in Archivo Black 22; '
        'actief als labeltje', (tester) async {
      await _open(tester);
      final card = _key('seasons-current-card');
      final head = find.descendant(
        of: card,
        matching: _key('settings-section-title'),
      );
      // Kop: 4 + regel + 7, geen knop van 48 erin.
      expect(tester.getSize(head).height, lessThan(30));
      expect(
        find.descendant(
          of: _key('seasons-screen'),
          matching: find.byType(TextButton),
        ),
        findsNothing,
      );

      final edit = _key('seasons-edit');
      expect(tester.getSize(edit), const Size(44, 44));
      expect(
        find.ancestor(of: edit, matching: find.byType(StickerIconButton)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byType(AppCard).first, matching: edit),
        findsOneWidget,
      );
      final face = _iconButtonFace(tester, edit);
      _expectInkBorder(face);
      expect(face.boxShadow, [
        const BoxShadow(color: AssistjeDesign.ink, offset: Offset(3, 3)),
      ]);

      final label = tester.widget<Text>(_key('seasons-label')).style!;
      expect(label.fontFamily, 'ArchivoBlack');
      expect(label.fontSize, 22);

      final active = _key('seasons-active-pill');
      expect(
        find.descendant(of: active, matching: find.byType(SettingsTag)),
        findsOneWidget,
      );
      final tag = _tagBox(tester, active);
      expect(tag.color, AssistjeDesign.chosenPresent);
      _expectInkBorder(tag);
      expect(tag.boxShadow, isNull);
    });

    testWidgets('periodes: rijen 700 15 met stippellijnen, afgesloten als '
        'wit labeltje, menu als stickerknop van 44', (tester) async {
      await _open(tester);
      final periods = _key('seasons-periods-card');
      expect(
        find.descendant(of: periods, matching: find.byType(StickerDivider)),
        findsOneWidget,
      );
      final name = tester.widget<Text>(find.text('Periode 2')).style!;
      expect(name.fontWeight, FontWeight.w700);
      expect(name.fontSize, 15);

      final closed = _tagBox(tester, _key('seasons-period-closed-41'));
      expect(closed.color, Colors.white);
      _expectInkBorder(closed);

      final menu = _key('seasons-period-menu-42');
      expect(tester.getSize(menu), const Size(44, 44));
      expect(_iconButtonFace(tester, menu).boxShadow, hasLength(1));
      // Het menu werkt nog.
      await _tap(tester, menu);
      expect(_key('seasons-period-delete-42'), findsOneWidget);
    });

    testWidgets('verlopen: perzik labeltje en perzik paneel', (tester) async {
      await _open(
        tester,
        data: SeasonsFixtures.data(
          season: SeasonsFixtures.season(endsOn: '2026-06-30', expired: true),
        ),
      );
      expect(
        _tagBox(tester, _key('seasons-expired-pill')).color,
        AssistjeDesign.peach,
      );
      final panel =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: _key('seasons-expired'),
                      matching: _key('settings-notice-panel'),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(panel.color, AssistjeDesign.peach);
    });

    testWidgets('op datum: "Periode toevoegen" is een witte stickerknop', (
      tester,
    ) async {
      await _open(tester, data: SeasonsFixtures.data(mode: 'dates'));
      final add = _key('seasons-period-add');
      expect(tester.widget(add), isA<SecondaryButton>());
      expect(tester.getSize(add).height, greaterThanOrEqualTo(44));
      expect(
        find.descendant(
          of: _key('seasons-screen'),
          matching: find.byType(TextButton),
        ),
        findsNothing,
      );
    });

    testWidgets('seizoen-sheet: labels cond 12, stippellijnen, datumvelden '
        'crème met inkrand, uitleg als crème paneel, Opslaan 52, Annuleer '
        'als witte stickerknop, geen Daan', (tester) async {
      await _open(tester);
      await _tap(tester, _key('seasons-edit'));
      final form = _key('season-form');
      expect(form, findsOneWidget);

      _expectCondLabel(tester, 'NAAM');
      _expectCondLabel(tester, 'BEGINT OP');
      _expectCondLabel(tester, 'LOOPT T/M');
      // Naam | datums | uitleg.
      expect(
        find.descendant(of: form, matching: find.byType(StickerDivider)),
        findsNWidgets(2),
      );
      expect(
        find.descendant(of: form, matching: find.byType(TextButton)),
        findsNothing,
      );
      expect(find.byType(DaanBubble), findsNothing);

      final face = find.descendant(
        of: _key('season-from'),
        matching: _key('season-date-face'),
      );
      final material = tester.widget<Material>(face);
      expect(material.color, _cream);
      final shape = material.shape! as RoundedRectangleBorder;
      expect(shape.side.color, AssistjeDesign.ink);
      expect(shape.side.width, AssistjeDesign.stickerBorder);
      expect(shape.borderRadius, BorderRadius.circular(14));
      expect(tester.getSize(face).height, greaterThanOrEqualTo(48));

      final note =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: _key('season-form-note'),
                      matching: _key('settings-notice-panel'),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(note.color, _cream);
      _expectInkBorder(note);
      expect(note.boxShadow, isNull);

      expect(tester.getSize(_key('season-save')).height, 52);
      final cancel = find.descendant(
        of: _key('season-cancel'),
        matching: find.byType(SecondaryButton),
      );
      expect(cancel, findsOneWidget);
      expect(tester.getSize(cancel).height, greaterThanOrEqualTo(44));
      await _tap(tester, cancel);
      expect(form, findsNothing);
    });

    testWidgets('seizoen-sheet: een formulierfout zegt Daan bovenin; veld- '
        'en datumfouten klein in dangerText 600', (tester) async {
      final (_, http) = await _open(
        tester,
        setup: (http) => http.on('PATCH /teams/3/seasons/current', 422, {
          'message': 'Er loopt nog een periode door.',
        }),
      );
      await _tap(tester, _key('seasons-edit'));
      await _tap(tester, _key('season-save'));

      final daan = _key('season-form-error');
      expect(
        find.descendant(of: daan, matching: find.byType(DaanBubble)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: daan,
          matching: find.text('Er loopt nog een periode door.'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .getRect(
              find.descendant(of: daan, matching: find.byType(DaanBubble)),
            )
            .bottom,
        lessThan(tester.getRect(find.text('NAAM')).top),
      );

      http.on('PATCH /teams/3/seasons/current', 422, {
        'message': 'Ongeldig.',
        'errors': {
          'starts_on': ['Die datum kan niet.'],
        },
      });
      await _tap(tester, _key('season-save'));
      expect(_key('season-form-error'), findsNothing);
      final dateError = tester.widget<Text>(find.text('Die datum kan niet.'));
      expect(dateError.style!.color, AssistjeDesign.dangerText);
      expect(dateError.style!.fontWeight, FontWeight.w600);

      await tester.enterText(_key('season-label'), '');
      await _tap(tester, _key('season-save'));
      final labelError = tester.widget<Text>(find.text('Vul een naam in.'));
      expect(labelError.style!.color, AssistjeDesign.dangerText);
      expect(labelError.style!.fontWeight, FontWeight.w600);
    });

    testWidgets('periode-sheet: labels cond 12, stippellijn tussen naam en '
        'datums, Toevoegen 52', (tester) async {
      await _open(tester, data: SeasonsFixtures.data(mode: 'dates'));
      await _tap(tester, _key('seasons-period-add'));
      final form = _key('period-form');
      expect(form, findsOneWidget);
      _expectCondLabel(tester, 'NAAM');
      _expectCondLabel(tester, 'VAN');
      _expectCondLabel(tester, 'TOT EN MET');
      expect(
        find.descendant(of: form, matching: find.byType(StickerDivider)),
        findsOneWidget,
      );
      expect(tester.getSize(_key('period-save')).height, 52);
      expect(
        find.descendant(of: form, matching: find.byType(TextButton)),
        findsNothing,
      );

      await _tap(tester, _key('period-save'));
      final error = tester.widget<Text>(find.text('Vul een naam in.'));
      expect(error.style!.color, AssistjeDesign.dangerText);
    });

    testWidgets('periode bewerken (op wedstrijden): ook het aantal, met een '
        'tweede stippellijn', (tester) async {
      await _open(tester);
      await _tap(tester, _key('seasons-period-42'));
      final form = _key('period-form');
      _expectCondLabel(tester, 'AANTAL WEDSTRIJDEN');
      expect(
        find.descendant(of: form, matching: find.byType(StickerDivider)),
        findsNWidgets(2),
      );
    });

    testWidgets('HIG: tikvlakken, labels en contrast op het scherm en de '
        'seizoen-sheet', (tester) async {
      await _open(tester, size: const Size(390, 844));
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _tap(tester, _key('seasons-edit'));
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

        // De sheet: tot onderaan scrollen, dan weer dicht.
        await _tap(tester, _key('seasons-edit'));
        expect(tester.takeException(), isNull);
        final cancel = find.descendant(
          of: _key('season-cancel'),
          matching: find.byType(SecondaryButton),
        );
        await tester.ensureVisible(cancel);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(cancel);
        await tester.pumpAndSettle();

        for (final key in [
          'seasons-mode-dates',
          'seasons-period-menu-42',
          'seasons-close',
          'seasons-reopen',
        ]) {
          // De lijst bouwt lui: scroll tot hij er is.
          await tester.scrollUntilVisible(
            _key(key),
            200,
            scrollable: find
                .descendant(
                  of: _key('seasons-screen'),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('seizoenen (donker)', () {
    testWidgets('de oude vorm', (tester) async {
      await _open(tester, dark: true);

      expect(tester.getRect(_key('seasons-current-card')).left, 12);
      expect(
        find.descendant(
          of: _key('seasons-current-card'),
          matching: find.byType(SectionCard),
        ),
        findsOneWidget,
      );
      expect(tester.widget(_key('seasons-edit')), isA<TextButton>());
      expect(find.byType(SettingsTag), findsNothing);
      expect(tester.widget(_key('seasons-period-menu-42')), isA<IconButton>());
      final label = tester.widget<Text>(_key('seasons-label')).style!;
      expect(label.fontFamily, isNot('ArchivoBlack'));
      expect(label.fontSize, 17);

      await _tap(tester, _key('seasons-edit'));
      final form = _key('season-form');
      expect(find.text('Naam'), findsOneWidget);
      expect(find.text('NAAM'), findsNothing);
      expect(
        find.descendant(of: form, matching: find.byType(StickerDivider)),
        findsNothing,
      );
      expect(_key('season-date-face'), findsNothing);
      expect(
        find.descendant(of: form, matching: find.byType(TextButton)),
        findsOneWidget,
      );
      expect(tester.getSize(_key('season-save')).height, 44);
    });

    testWidgets('op datum: "Periode toevoegen" blijft de tekstknop', (
      tester,
    ) async {
      await _open(
        tester,
        dark: true,
        data: SeasonsFixtures.data(mode: 'dates'),
      );
      expect(tester.widget(_key('seasons-period-add')), isA<TextButton>());
    });
  });
}
