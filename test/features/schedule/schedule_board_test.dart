import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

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
import 'schedule_fixtures.dart';
import 'schedule_import_fixtures.dart';

// Programma (`/schedule`, nieuw en wijzigen, en de import-sheet) in licht als
// stickers: geen eigen bord, wel de zes regels van het stickervel
// (`ontwerp/Main.dc.html`). Donker blijft zoals het was.

const _create = 'POST /teams/3/schedule';

final Map<String, dynamic> _trainer = ApiFixtures.membership(
  role: 'trainer',
  features: {'fines': true},
);

Finder get _form => byKey('schedule-form');
Finder get _list =>
    inside(byKey('schedule-screen'), find.byType(Scrollable)).first;
Finder get _sheet => find.byType(AppSheet);

/// Zet thema, toestel en tekstgrootte (na het starten van de app).
Future<void> _device(
  WidgetTester tester,
  ProviderContainer container, {
  required bool dark,
  required Size? size,
  required double textScale,
}) async {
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
}

/// Opent `/schedule` als trainer met een boetepot; met [event] (498 een
/// training, 512 een wedstrijd) om te wijzigen.
Future<FakeHttpAdapter> _open(
  WidgetTester tester, {
  int? event,
  bool dark = false,
  Size? size,
  double textScale = 1,
  String until = 'schedule-form',
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [_trainer],
    setup: (http) {
      http
        ..on('GET /teams/3/schedule/options', 200, ScheduleFixtures.options())
        ..on(
          'GET /teams/3/events/498',
          200,
          ScheduleFixtures.write(ScheduleFixtures.trainingData()),
        )
        ..on(
          'GET /teams/3/events/512',
          200,
          ScheduleFixtures.write(ScheduleFixtures.matchData()),
        );
      setup?.call(http);
    },
  );
  await _device(
    tester,
    container,
    dark: dark,
    size: size,
    textScale: textScale,
  );
  final path = event == null
      ? AppRoutes.schedule
      : '${AppRoutes.schedule}?event=$event';
  unawaited(container.read(routerProvider).push(path));
  await pumpUntilFound(tester, byKey(until));
  await tester.pumpAndSettle();
  return backend.http;
}

/// Opent de import-sheet vanaf de lege agenda.
Future<RawMultipartAdapter> _openImport(
  WidgetTester tester, {
  Map<String, dynamic>? agenda,
  bool dark = false,
  Size? size,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, _, raw) = await pumpImportApp(
    tester,
    membership: importTrainer(),
    agenda: agenda ?? importAgenda(),
    picker: FakeScheduleFilePicker((
      name: 'programma-valleivogels-3-voorjaar.csv',
      bytes: Uint8List.fromList(utf8.encode('datum,tijd,wedstrijd')),
    )),
    setup: setup,
  );
  await _device(
    tester,
    container,
    dark: dark,
    size: size,
    textScale: textScale,
  );
  await _tap(tester, 'agenda-schedule-import');
  expect(byKey('schedule-import-sheet'), findsOneWidget);
  return raw;
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(byKey(key));
  await tester.pumpAndSettle();
}

int _daans(Finder of) => inside(of, find.byType(DaanBubble)).evaluate().length;

/// De scheve dingen onder [of] (regel 5: 2 à 3 graden).
int _tilts(WidgetTester tester, Finder of) =>
    tester.widgetList<Transform>(inside(of, find.byType(Transform))).where((t) {
      final sin = t.transform.storage[1].abs();
      return sin > 1e-6 && sin < math.sin(10 * math.pi / 180);
    }).length;

/// Het vlak van een stickerknop ([EventChoiceSticker], [AppButtonBase]).
BoxDecoration _face(WidgetTester tester, String key) =>
    tester
            .widget<AnimatedContainer>(
              inside(byKey(key), find.byType(AnimatedContainer)).first,
            )
            .decoration!
        as BoxDecoration;

BoxDecoration _box(WidgetTester tester, String key) =>
    tester.widget<Container>(byKey(key)).decoration! as BoxDecoration;

/// Een keuze: gekozen zon-geel en plat, ongekozen wit met schaduw 2.
void _expectChoice(WidgetTester tester, String key, {required bool selected}) {
  final face = _face(tester, key);
  expectInkBorder(face.border);
  if (selected) {
    expect(face.color, AssistjeDesign.sun);
    expect(face.boxShadow, isEmpty);
  } else {
    expect(face.color, Colors.white);
    expectLift(face.boxShadow, 2);
  }
  expect(tester.getSize(byKey(key)).height, greaterThanOrEqualTo(44));
}

void main() {
  setUpAll(loadBoardFonts);

  group('formulier (licht)', () {
    testWidgets('18 van de kant, 14 ertussen; Daan één keer bovenin, kaarten '
        'plat, niets scheef', (tester) async {
      await _open(tester);
      final width = tester.getSize(byKey('schedule-screen')).width;
      final cards = inside(_form, find.byType(AppCard));
      final first = tester.getRect(cards.at(0));
      final second = tester.getRect(cards.at(1));
      expect(first.left, 18);
      expect(first.right, moreOrLessEquals(width - 18));
      expect(second.top - first.bottom, moreOrLessEquals(14));

      expect(_daans(_form), 1);
      expect(
        tester.getRect(byKey('schedule-form-daan')).bottom,
        lessThan(first.top),
      );
      expect(_tilts(tester, _form), 0);

      for (final card in tester.widgetList<AppCard>(cards)) {
        expect(card.lifted, isFalse);
      }
      expect(inside(_form, find.byType(StickerDivider)), findsWidgets);
      expectCond(tester.widget<Text>(find.text('DATUM')).style);
      expectCond(tester.widget<Text>(find.text('LOCATIE')).style);

      await tester.ensureVisible(byKey('schedule-submit'));
      await tester.pumpAndSettle();
      expect(
        tester.widget(byKey('schedule-submit')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('schedule-submit')).height, 52);
      await walkScreen(
        tester,
        _list,
        () => expectNoForbiddenColors(tester, _form),
      );
    });

    testWidgets('soort: gekozen zon-geel en plat, de rest wit met schaduw 2; '
        'even breed', (tester) async {
      await _open(tester);
      _expectChoice(tester, 'schedule-type-training', selected: true);
      _expectChoice(tester, 'schedule-type-match', selected: false);
      await _tap(tester, 'schedule-type-match');
      _expectChoice(tester, 'schedule-type-training', selected: false);
      _expectChoice(tester, 'schedule-type-match', selected: true);
      expect(
        tester.getSize(byKey('schedule-type-training')),
        tester.getSize(byKey('schedule-type-activity')),
      );
    });

    testWidgets('datum en tijd zijn tikbare stickers met schaduw 3', (
      tester,
    ) async {
      await _open(tester, event: 498);
      for (final key in ['schedule-date', 'schedule-start', 'schedule-end']) {
        final face = _face(tester, key);
        expect(face.color, Colors.white);
        expectInkBorder(face.border);
        expectLift(face.boxShadow, 3);
      }
      // Start en eind naast elkaar, even hoog; de wisknop is 44.
      final start = tester.getRect(byKey('schedule-start'));
      final end = tester.getRect(byKey('schedule-end'));
      expect(start.top, end.top);
      expect(start.height, end.height);
      expect(tester.getSize(byKey('schedule-end-clear')), const Size(44, 44));
      await _tap(tester, 'schedule-end-clear');
      expect(byKey('schedule-end-clear'), findsNothing);
      // Wissen opent niet ook de tijdkiezer.
      expect(find.text('OK'), findsNothing);
    });

    testWidgets('wedstrijd: onze ploeg informeert, thuis/uit en soort zijn '
        'keuzes', (tester) async {
      await _open(tester, event: 512);
      final team = _box(tester, 'schedule-team-name');
      expectInkBorder(team.border);
      expect(team.boxShadow, isNull);
      _expectChoice(tester, 'schedule-home-true', selected: true);
      _expectChoice(tester, 'schedule-home-false', selected: false);
      _expectChoice(tester, 'schedule-competition-league', selected: true);
      _expectChoice(tester, 'schedule-competition-friendly', selected: false);
      expect(_daans(_form), 1);
      await walkScreen(
        tester,
        _list,
        () => expectNoForbiddenColors(tester, _form),
      );
    });

    testWidgets('schakelaars: platte kaart met SettingsToggleRow; herhalen '
        'klapt open onder een stippellijn', (tester) async {
      await _open(tester);
      final card = byKey('schedule-recur-card');
      expect(cardShadow(tester, card), isEmpty);
      expect(inside(card, find.byType(SettingsToggleRow)), findsOneWidget);
      expect(inside(card, find.byType(StickerDivider)), findsNothing);
      await _tap(tester, 'schedule-recurring');
      expect(inside(card, find.byType(StickerDivider)), findsOneWidget);
      expectLift(_face(tester, 'schedule-recur-until').boxShadow, 3);
      expect(
        find.ancestor(
          of: byKey('schedule-rsvp-fines'),
          matching: find.byType(SettingsToggleRow),
        ),
        findsOneWidget,
      );
      await _tap(tester, 'schedule-type-activity');
      expect(
        find.ancestor(
          of: byKey('schedule-spectators'),
          matching: find.byType(SettingsToggleRow),
        ),
        findsOneWidget,
      );
      expectNoForbiddenColors(tester, _form);
    });

    testWidgets('wijzigen: geldt voor deze of ook alle volgende', (
      tester,
    ) async {
      await _open(tester, event: 498);
      _expectChoice(tester, 'schedule-following-false', selected: true);
      await _tap(tester, 'schedule-following-true');
      _expectChoice(tester, 'schedule-following-true', selected: true);
      expect(
        tester.widget(byKey('schedule-following-hint')),
        isA<SettingsHint>(),
      );
      expectNoForbiddenColors(tester, _form);
    });

    testWidgets('formulierfout: Daan zegt hem in plaats van de uitleg en '
        'staat in beeld', (tester) async {
      final http = await _open(tester, size: const Size(390, 844));
      await _tap(tester, 'schedule-submit');
      expect(http.requestsTo(_create), isEmpty);
      expect(byKey('schedule-form-daan'), findsNothing);
      expect(_daans(_form), 1);
      expect(
        inside(
          byKey('schedule-form-error'),
          find.text('Kies een datum en starttijd.'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(byKey('schedule-form-error')).top,
        inInclusiveRange(0, 844),
      );
      expect(
        tester.state<ScrollableState>(_list).position.pixels,
        moreOrLessEquals(0),
      );
      // Iets wijzigen: de uitleg komt terug.
      await _tap(tester, 'schedule-type-match');
      expect(byKey('schedule-form-daan'), findsOneWidget);
    });

    testWidgets('veldfout: klein in dangerText, bij een kiezer en bij een '
        'tekstveld', (tester) async {
      await _open(
        tester,
        event: 498,
        setup: (http) => http.on('PATCH /teams/3/schedule/498', 422, {
          'message': 'Klopt niet.',
          'errors': {
            'ends_at': ['Het einde ligt voor het begin.'],
            'title': ['De titel is te lang.'],
          },
        }),
      );
      await _tap(tester, 'schedule-submit');
      for (final message in [
        'Het einde ligt voor het begin.',
        'De titel is te lang.',
      ]) {
        final style = tester.widget<Text>(find.text(message)).style;
        expect(style?.color, AssistjeDesign.dangerText);
        expect(style?.fontSize, 13);
      }
      expect(byKey('schedule-form-error'), findsNothing);
      expect(_daans(_form), 1);
      expectNoForbiddenColors(tester, _form);
    });

    testWidgets('laadfout: alleen de lege staat met Daan', (tester) async {
      await _open(
        tester,
        until: 'schedule-error',
        setup: (http) => http.on('GET /teams/3/schedule/options', 500, {
          'message': 'Kapot.',
        }),
      );
      expect(tester.getRect(byKey('schedule-error')).left, 18);
      expect(_form, findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('import-sheet (licht)', () {
    testWidgets('achter een inlog: Daan legt uit, zelf inplannen is de '
        'hoofdactie, delen met stippellijnen', (tester) async {
      await _openImport(tester);
      expect(_daans(_sheet), 1);
      expect(
        tester.widget(byKey('schedule-import-login-note')),
        isA<SettingsDaan>(),
      );
      expect(inside(_sheet, find.byType(StickerDivider)), findsNWidgets(2));
      expect(
        tester.widget(byKey('schedule-import-plan-button')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('schedule-import-plan-button')).height, 52);
      expect(
        tester.widget(byKey('schedule-import-send-link')),
        isA<SecondaryButton>(),
      );
      expect(inside(_sheet, find.byType(TextButton)), findsNothing);
      expect(
        tester
            .widget<Text>(find.text('Zet ze zelf in de agenda'))
            .style
            ?.fontFamily,
        'ArchivoBlack',
      );
      expectCond(tester.widget<Text>(find.text('BESTAND')).style);
      expect(_tilts(tester, _sheet), 0);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('ophalen kan: dat is de hoofdactie, inplannen wordt wit; een '
        'fout staat klein bij de knop', (tester) async {
      await _openImport(
        tester,
        agenda: importAgenda(canFetch: true, request: 'available'),
        setup: (http) => http.on('POST /teams/3/schedule/fetch', 422, {
          'message': 'Programma ophalen staat niet aan.',
          'errors': <String, dynamic>{},
        }),
      );
      expect(_daans(_sheet), 1);
      expect(byKey('schedule-import-daan'), findsOneWidget);
      expect(
        tester.widget(byKey('schedule-import-plan-button')),
        isA<SecondaryButton>(),
      );
      expect(
        tester.widget(byKey('schedule-import-request-button')),
        isA<SecondaryButton>(),
      );
      await _tap(tester, 'schedule-import-fetch-button');
      final error = find.text('Programma ophalen staat niet aan.');
      expect(
        tester.widget<Text>(error).style?.color,
        AssistjeDesign.dangerText,
      );
      expect(
        tester.getTopLeft(error).dy,
        greaterThan(
          tester.getBottomLeft(byKey('schedule-import-fetch-button')).dy,
        ),
      );
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('agendalink mislukt: de fout onder het veld; aanvraag loopt: '
        'een paneel', (tester) async {
      await _openImport(
        tester,
        agenda: importAgenda(
          feed: {'url': 'https://oud.example/a.ics', 'failed': true},
          request: 'pending',
        ),
      );
      expect(_daans(_sheet), 1);
      expect(
        tester.getTopLeft(byKey('schedule-import-feed-failed')).dy,
        greaterThan(
          tester.getBottomLeft(byKey('schedule-import-feed-url')).dy - 1,
        ),
      );
      expect(
        tester.widget(byKey('schedule-import-request-pending')),
        isA<SettingsNotice>(),
      );
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('bestand en proefimport: platte panelen; Importeer is 52', (
      tester,
    ) async {
      final raw = await _openImport(tester);
      await _tap(tester, 'schedule-import-pick');
      final file = _box(tester, 'schedule-import-file-panel');
      expectInkBorder(file.border);
      expect(file.boxShadow, isNull);
      await _tap(tester, 'schedule-import-dry-run');
      raw.respond(200, ScheduleImportFixtures.importResponse(dryRun: true));
      await _tap(tester, 'schedule-import-submit');
      final result = _box(tester, 'schedule-import-dry-run-result');
      expectInkBorder(result.border);
      expect(result.boxShadow, isNull);
      expect(tester.getSize(byKey('schedule-import-submit')).height, 52);
      expect(_daans(_sheet), 1);
      expectNoForbiddenColors(tester, _sheet);
    });
  });

  group('maten', () {
    testWidgets('HIG 390×844: soorten en tijden naast elkaar, alles past', (
      tester,
    ) async {
      await _open(tester, event: 512, size: const Size(390, 844));
      expect(
        tester.getTopLeft(byKey('schedule-type-training')).dy,
        tester.getTopLeft(byKey('schedule-type-activity')).dy,
      );
      expect(
        tester.getTopLeft(byKey('schedule-start')).dy,
        tester.getTopLeft(byKey('schedule-end')).dy,
      );
      await walkScreen(
        tester,
        _list,
        () => expect(tester.takeException(), isNull),
      );
    });

    testWidgets('HIG 390×844: import-sheet past', (tester) async {
      await _openImport(tester, size: const Size(390, 844));
      expect(tester.takeException(), isNull);
    });

    for (final scale in [2.0, 3.12]) {
      for (final event in [null, 498, 512]) {
        testWidgets('SE 320×568, $scale× tekst: formulier '
            '(${event ?? 'nieuw'}) loopt niet over', (tester) async {
          await _open(
            tester,
            event: event,
            size: const Size(320, 568),
            textScale: scale,
          );
          if (event == null) await _tap(tester, 'schedule-recurring');
          // Te krap voor naast elkaar: onder elkaar.
          expect(
            tester.getTopLeft(byKey('schedule-end')).dy,
            greaterThan(tester.getBottomLeft(byKey('schedule-start')).dy),
          );
          tester.state<ScrollableState>(_list).position.jumpTo(0);
          await tester.pumpAndSettle();
          await walkScreen(
            tester,
            _list,
            () => expect(tester.takeException(), isNull),
          );
        });
      }

      testWidgets('SE 320×568, $scale× tekst: import-sheet loopt niet over', (
        tester,
      ) async {
        await _openImport(
          tester,
          agenda: importAgenda(canFetch: true, request: 'pending'),
          size: const Size(320, 568),
          textScale: scale,
        );
        await _tap(tester, 'schedule-import-pick');
        await _tap(tester, 'schedule-import-dry-run');
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('donker blijft zoals het was', () {
    testWidgets('formulier: geen Daan, geen kaarten of stickers, gewone '
        'labels, 16 van de kant', (tester) async {
      await _open(tester, dark: true);
      final t = AssistjeTokens.of(tester.element(_form));
      expect(_daans(_form), 0);
      expect(inside(_form, find.byType(AppCard)), findsNothing);
      expect(inside(_form, find.byType(EventChoiceSticker)), findsNothing);
      expect(inside(_form, find.byType(StickerDivider)), findsNothing);
      expect(find.text('Datum'), findsOneWidget);
      expect(tester.getRect(_form).left, 16);
      final chosen = tester.widget<Material>(
        inside(byKey('schedule-type-training'), find.byType(Material)).first,
      );
      expect(chosen.color, t.primary);
      final date = tester.widget<Material>(
        inside(byKey('schedule-date'), find.byType(Material)).first,
      );
      expect((date.shape! as RoundedRectangleBorder).side.color, t.line);

      await _tap(tester, 'schedule-submit');
      expect(
        tester.widget<Text>(byKey('schedule-form-error')).style?.color,
        StatusColors.red600,
      );
      expect(tester.widget(byKey('schedule-submit')), isA<PrimaryButton>());
    });

    testWidgets('import-sheet: blokken met haarlijn, platte uitleg, '
        'onderstreepte link', (tester) async {
      await _openImport(tester, dark: true);
      final t = AssistjeTokens.of(tester.element(_sheet));
      expect(_daans(_sheet), 0);
      expect(inside(_sheet, find.byType(StickerDivider)), findsNothing);
      expect(tester.widget(byKey('schedule-import-login-note')), isA<Text>());
      expect(
        tester.widget(byKey('schedule-import-send-link')),
        isA<TextButton>(),
      );
      final block = tester.widget<Container>(
        inside(byKey('schedule-import-plan'), find.byType(Container)).first,
      );
      final box = block.decoration! as BoxDecoration;
      expect(box.color, t.raised);
      expect((box.border! as Border).top.color, t.line);
    });
  });
}
