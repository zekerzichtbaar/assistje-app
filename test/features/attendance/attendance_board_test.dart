import 'dart:async';
import 'dart:convert';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart'
    show B4RsvpDots, b4RsvpKindColor;
import 'package:assistje/features/event/presentation/widgets/event_sticker.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/flat_card.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'attendance_fixtures.dart';

// De aanwezigheid (`/events/:id/attendance`) in licht als stickers: geen
// eigen bord, wel de zes regels van het stickervel (`ontwerp/Main.dc.html`).
// Donker blijft zoals het was.

const _base = '/teams/3/events/412';
const _index = 'GET $_base/attendance';
const _options = 'GET $_base/guests/options';
const _guests = 'POST $_base/guests';

Map<String, dynamic> _trainer() => {
  ...ApiFixtures.membership(role: 'trainer'),
  'sport': {
    'key': 'football',
    'positions': {'K': 'Keeper', 'A': 'Aanvaller', 'MF': 'Middenvelder'},
  },
};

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

/// De standaardlijst plus mijzelf (gebruiker 7) als staf, midden in de
/// lijst, zodat jouw rij buren heeft.
Map<String, dynamic> _withMe({bool canEdit = true, String? cancelledAt}) =>
    AttendanceFixtures.attendance(
      canEdit: canEdit,
      cancelledAt: cancelledAt,
      rows: [
        AttendanceFixtures.row(
          playerId: 37,
          shirtNumber: 1,
          name: 'Kees Jansen',
          position: 'K',
          status: 'present',
        ),
        AttendanceFixtures.row(
          playerId: 42,
          shirtNumber: 9,
          name: 'Piet Bakker',
          position: 'A',
          status: 'absent',
          vacationNote: 'Zuid-Frankrijk',
        ),
        AttendanceFixtures.row(
          kind: 'staff',
          userId: 7,
          name: 'Sam Trainer',
          position: 'Trainer / staf',
          status: 'present',
        ),
        AttendanceFixtures.row(
          playerId: 43,
          shirtNumber: 7,
          name: 'Sam de Vries',
          position: 'A',
          standingAbsent: true,
        ),
        AttendanceFixtures.row(
          playerId: 88,
          shirtNumber: 30,
          name: 'Gerrit Gast',
          position: 'MF',
          isGuest: true,
          status: 'present',
        ),
      ],
    );

/// Start ingelogd als trainer en opent de aanwezigheid; met [size] op dat
/// toestel (3×), met [textScale] grote tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? data,
  bool dark = false,
  Size? size,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [_trainer()],
    setup: (http) {
      http
        ..on(_index, 200, data ?? _withMe())
        ..on(_options, 200, AttendanceFixtures.options());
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
  unawaited(
    container.read(routerProvider).push('${AppRoutes.event(412)}/attendance'),
  );
  await pumpUntilFound(tester, _key('attendance-screen'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _in(Finder of, Finder matching) =>
    find.descendant(of: of, matching: matching);

Finder get _scrollable =>
    _in(_key('attendance-screen'), find.byType(Scrollable)).first;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Het vlak van een [EventChoiceSticker] onder [of].
BoxDecoration _face(WidgetTester tester, Finder of) =>
    tester
            .widget<AnimatedContainer>(
              find
                  .descendant(
                    of: of,
                    matching: _key('event-choice-face'),
                    matchRoot: true,
                  )
                  .first,
            )
            .decoration!
        as BoxDecoration;

void _expectInk(BoxBorder? border) {
  final b = border! as Border;
  expect(b.top.color, AssistjeDesign.ink);
  expect(b.top.width, AssistjeDesign.stickerBorder);
}

void _expectLift(List<BoxShadow>? shadow, double depth) {
  expect(shadow, hasLength(1));
  expect(shadow!.single.color, AssistjeDesign.ink);
  expect(shadow.single.offset, Offset(0, depth));
  expect(shadow.single.blurRadius, 0);
}

/// Tailwind-tinten (`StatusColors`; `red700` is ook `dangerText`), de oude
/// rood-/grijsinkt en de koraalrode/groene balk: horen in licht niet op de
/// aanwezigheid.
final _forbidden = <Color>{
  StatusColors.emerald50,
  StatusColors.emerald100,
  StatusColors.emerald400,
  StatusColors.emerald500,
  StatusColors.emerald600,
  StatusColors.emerald700,
  StatusColors.green500,
  StatusColors.red50,
  StatusColors.red100,
  StatusColors.red200,
  StatusColors.red400,
  StatusColors.red500,
  StatusColors.red600,
  StatusColors.red700,
  StatusColors.amber50,
  StatusColors.amber100,
  StatusColors.amber200,
  StatusColors.amber300,
  StatusColors.amber400,
  StatusColors.amber500,
  StatusColors.amber600,
  StatusColors.amber700,
  StatusColors.amber800,
  const Color(0xFF991B1B),
  const Color(0xFF111827),
  const Color(0xFFFCA5A5),
  const Color(0xFFFF6B5E),
  const Color(0xFF1FBF75),
};

/// Alle kleuren van vlakken, randen, letters en iconen onder [of].
Set<Color> _colors(WidgetTester tester, Finder of) {
  final colors = <Color>{};
  void border(BoxBorder? b) {
    if (b is Border) {
      for (final side in [b.top, b.right, b.bottom, b.left]) {
        if (side.width > 0) colors.add(side.color);
      }
    }
  }

  void decoration(Decoration? d) {
    if (d is BoxDecoration) {
      if (d.color != null) colors.add(d.color!);
      border(d.border);
    }
  }

  void span(InlineSpan? s) {
    if (s is TextSpan) {
      if (s.style?.color != null) colors.add(s.style!.color!);
      for (final child in s.children ?? const <InlineSpan>[]) {
        span(child);
      }
    }
  }

  for (final element in _in(
    of,
    find.byWidgetPredicate((_) => true),
  ).evaluate()) {
    final w = element.widget;
    if (w is Container) {
      decoration(w.decoration);
      decoration(w.foregroundDecoration);
      if (w.color != null) colors.add(w.color!);
    } else if (w is AnimatedContainer) {
      decoration(w.decoration);
    } else if (w is DecoratedBox) {
      decoration(w.decoration);
    } else if (w is Text) {
      if (w.style?.color != null) colors.add(w.style!.color!);
      span(w.textSpan);
    } else if (w is Icon) {
      if (w.color != null) colors.add(w.color!);
    } else if (w is Material) {
      if (w.color != null) colors.add(w.color!);
      final shape = w.shape;
      if (shape is RoundedRectangleBorder) colors.add(shape.side.color);
    }
  }
  return colors;
}

void _expectNoForbidden(WidgetTester tester, Finder of) {
  final t = AssistjeTokens.of(tester.element(of));
  final found = _colors(tester, of);
  expect(found.intersection(_forbidden), isEmpty);
  // Geen grijze haarlijnen of randen meer (`t.line`/`t.lineSoft`).
  expect(found, isNot(contains(t.line)));
  expect(found, isNot(contains(t.lineSoft)));
}

/// Loopt het hele scherm af en houdt [check] bij elke stap.
Future<void> _walk(WidgetTester tester, void Function() check) async {
  check();
  for (var i = 0; i < 40; i++) {
    final position = tester.state<ScrollableState>(_scrollable).position;
    if (position.pixels >= position.maxScrollExtent) break;
    await tester.drag(_scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    check();
  }
}

/// Sluit het sheet waar [inside] in staat.
Future<void> _closeSheet(WidgetTester tester, Finder inside) async {
  Navigator.of(tester.element(inside)).pop();
  await tester.pumpAndSettle();
}

/// Het aantal [DaanBubble]s op dit moment (scherm plus sheet).
int _daans() => find.byType(DaanBubble).evaluate().length;

/// Lange namen, een gast (met prullenbak) en iemand op vakantie: voor de
/// vraag of naam en rondjes naast elkaar passen.
Map<String, dynamic> _crowded() => AttendanceFixtures.attendance(
  rows: [
    AttendanceFixtures.row(
      playerId: 37,
      shirtNumber: 1,
      name: 'Kees Jansen',
      position: 'K',
      status: 'present',
    ),
    AttendanceFixtures.row(
      playerId: 38,
      shirtNumber: 4,
      name: 'Maximiliaan van den Berghe-Oosterhout',
      position: 'A',
      status: 'present',
    ),
    AttendanceFixtures.row(
      playerId: 42,
      shirtNumber: 9,
      name: 'Piet Bakker',
      position: 'A',
      status: 'absent',
      vacationNote: 'Zuid-Frankrijk',
    ),
    AttendanceFixtures.row(
      playerId: 88,
      shirtNumber: 30,
      name: 'Jan-Willem Gastelaars',
      position: 'MF',
      isGuest: true,
      status: 'present',
    ),
  ],
);

/// Staan de rondjes van [row] naast de naam (en niet eronder)?
bool _beside(WidgetTester tester, String row) {
  final tile = _key('attendance-row-$row');
  final avatar = tester.getRect(_in(tile, find.byType(AppAvatar)));
  final dots = tester.getRect(_key('attendance-answers-$row'));
  return dots.top < avatar.bottom;
}

/// Is er in [row] een tekst afgekapt (ellips) of te breed?
void _expectWhole(WidgetTester tester, String row) {
  for (final element in _in(
    _key('attendance-row-$row'),
    find.byType(RichText),
  ).evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '${paragraph.text.toPlainText()} in $row',
    );
  }
}

void main() {
  setUpAll(_loadFonts);

  group('aanwezigheid (licht)', () {
    testWidgets('18 van de kant; opkomst en lijst plat met inkrand, 14 '
        'ertussen', (tester) async {
      await _open(tester);
      final responses = tester.getRect(_key('event-responses'));
      final list = tester.getRect(_key('attendance-list'));
      expect(responses.left, 18);
      expect(list.left, 18);
      expect(list.right, moreOrLessEquals(responses.right));
      expect(list.top - responses.bottom, moreOrLessEquals(14));
      // Informeert alleen: rand zonder schaduw (regel 2).
      expectFlatCard(tester, _key('event-responses'));
      expectFlatCard(tester, _key('attendance-list'));
    });

    testWidgets('de opkomst plat in de soortkleuren van de agenda', (
      tester,
    ) async {
      await _open(tester);
      final bar = tester.widget<StickerBar>(
        _in(_key('event-responses-bar'), find.byType(StickerBar)),
      );
      expect(bar.parts.map((p) => p.$2), [
        b4RsvpKindColor(AttendanceStatus.present),
        b4RsvpKindColor(AttendanceStatus.absent),
        b4RsvpKindColor(AttendanceStatus.nonplay),
      ]);
      final legend = _colors(tester, _key('event-responses'));
      expect(legend, contains(AssistjeDesign.grass));
      expect(legend, contains(AssistjeDesign.chosenAbsent));
      expect(legend, isNot(contains(const Color(0xFFFF6B5E))));
    });

    testWidgets('rijen in één kaart met stippellijnen; jouw rij is een '
        'zon-gele sticker zonder lijnen ernaast', (tester) async {
      await _open(tester);
      final list = _key('attendance-list');
      // Vijf rijen, mijn rij in het midden: 4 - 2 = 2 stippellijnen.
      expect(_in(list, find.byType(StickerDivider)), findsNWidgets(2));
      // Geen eigen kaart per persoon meer.
      expect(_in(list, find.byType(AppCard)), findsNothing);

      final own = _key('attendance-row-staff-7');
      final box = tester.widget<Container>(own);
      final face = box.decoration! as BoxDecoration;
      expect(face.color, AssistjeDesign.sun);
      expect(face.borderRadius, BorderRadius.circular(12));
      _expectLift(face.boxShadow, 1);
      _expectInk((box.foregroundDecoration! as BoxDecoration).border);
      expect(box.margin, const EdgeInsets.all(6));
      // De namen staan recht onder elkaar.
      expect(
        tester.getTopLeft(find.text('Sam Trainer')).dx,
        moreOrLessEquals(tester.getTopLeft(find.text('Kees Jansen')).dx),
      );
      // Een andere rij heeft geen eigen vlak.
      expect(tester.widget(_key('attendance-row-player-37')), isA<Padding>());
    });

    testWidgets('naam 700 15; labels als smalle stickers in cond; gast '
        'weghalen is een icoonknop van 44 met schaduw', (tester) async {
      await _open(tester);
      final name = tester.widget<Text>(find.text('Kees Jansen')).style!;
      expect(name.fontWeight, FontWeight.w700);
      expect(name.fontSize, 15);

      final vacation = _key('attendance-vacation-player-42');
      expect(tester.widget(vacation), isA<EventStickerTag>());
      final label = tester.widget<Text>(find.text('ZUID-FRANKRIJK')).style!;
      expect(label.fontFamily, 'ArchivoNarrow');
      expect(label.letterSpacing, lessThan(1));
      expect(
        tester.widget(_key('attendance-standing-player-43')),
        isA<EventStickerTag>(),
      );

      final remove = _key('attendance-remove-player-88');
      expect(tester.getSize(remove), const Size(44, 44));
      expect(
        find.ancestor(of: remove, matching: find.byType(StickerIconButton)),
        findsOneWidget,
      );
      // De RSVP-rondjes van de agenda blijven; de gekozen heeft schaduw.
      expect(
        _in(_key('attendance-row-player-37'), find.byType(B4RsvpDots)),
        findsOneWidget,
      );
    });

    testWidgets('kleurensweep: geen rood, amber, smaragd of grijze lijnen', (
      tester,
    ) async {
      await _open(tester);
      await _walk(
        tester,
        () => _expectNoForbidden(tester, _key('attendance-screen')),
      );
    });

    testWidgets('afgelast: Daan zegt het (geen rode letters), één Daan', (
      tester,
    ) async {
      await _open(
        tester,
        data: _withMe(canEdit: false, cancelledAt: '2026-10-12T10:00:00+02:00'),
      );
      final locked = _key('attendance-locked');
      expect(tester.widget(locked), isA<DaanBubble>());
      expect(
        _in(locked, find.text('Afgelast. Aanwezigheid staat vast.')),
        findsOneWidget,
      );
      expect(_daans(), 1);
      _expectNoForbidden(tester, _key('attendance-screen'));
    });

    testWidgets('lege lijst: Daan zegt het; op slot alleen het slot-Daan', (
      tester,
    ) async {
      await _open(tester, data: AttendanceFixtures.attendance(rows: []));
      expect(tester.widget(_key('attendance-empty')), isA<DaanBubble>());
      expect(_daans(), 1);
    });

    testWidgets('lege lijst op slot: hooguit één Daan per scherm', (
      tester,
    ) async {
      await _open(
        tester,
        data: AttendanceFixtures.attendance(rows: [], canEdit: false),
      );
      expect(tester.widget(_key('attendance-locked')), isA<DaanBubble>());
      expect(tester.widget(_key('attendance-empty')), isA<Text>());
      expect(_daans(), 1);
    });

    testWidgets('gast-sheet: koppen en labels in cond, stippellijn, '
        'bestaande gast als tikbare sticker, Toevoegen 52, geen Daan', (
      tester,
    ) async {
      await _open(tester);
      await _tap(tester, _key('attendance-add-guest'));
      expect(_key('guest-options'), findsOneWidget);

      for (final text in ['BESTAANDE GAST', 'NIEUWE GAST']) {
        final style = tester.widget<Text>(find.text(text)).style!;
        expect(style.fontFamily, 'ArchivoNarrow');
        expect(style.fontSize, 14);
        expect(style.color, AssistjeDesign.ink);
      }
      for (final text in ['NAAM', 'RUGNUMMER (OPTIONEEL)', 'POSITIE']) {
        final style = tester.widget<Text>(find.text(text)).style!;
        expect(style.fontFamily, 'ArchivoNarrow');
        expect(style.fontSize, 12);
        expect(style.color, AssistjeDesign.ink);
      }
      // "(optioneel)" staat in het label erboven, niet als hint in het veld.
      expect(
        tester.widget<TextField>(_key('guest-shirt')).decoration!.hintText,
        isNull,
      );
      final sheet = find.ancestor(
        of: _key('guest-name'),
        matching: find.byType(AppSheet),
      );
      expect(_in(sheet, find.byType(StickerDivider)), findsOneWidget);

      final option = _face(tester, _key('guest-option-89'));
      _expectInk(option.border);
      _expectLift(option.boxShadow, 2);

      expect(tester.getSize(_key('guest-submit')).height, 52);
      expect(_in(sheet, find.byType(DaanBubble)), findsNothing);
      _expectNoForbidden(tester, sheet);
    });

    testWidgets('gast-sheet: een formulierfout zegt Daan bovenin; '
        'veldfouten klein in dangerText 600', (tester) async {
      var calls = 0;
      await _open(
        tester,
        setup: (http) {
          http.on(_options, 200, AttendanceFixtures.options(list: []));
          http.routes[_guests] = (_) {
            calls++;
            return calls == 1
                ? const FakeResponse(422, {'message': 'Er ging iets mis.'})
                : const FakeResponse(422, {
                    'message': 'Ongeldig.',
                    'errors': {
                      'shirt_number': ['Kies een rugnummer van 1 tot 99.'],
                      'position': ['Kies een positie.'],
                    },
                  });
          };
        },
      );
      await _tap(tester, _key('attendance-add-guest'));
      await tester.enterText(_key('guest-name'), 'Nina');
      await tester.pumpAndSettle();
      await _tap(tester, _key('guest-submit'));

      final daan = _key('guest-error');
      expect(tester.widget(daan), isA<SettingsDaan>());
      expect(_in(daan, find.byType(DaanBubble)), findsOneWidget);
      expect(_in(daan, find.text('Er ging iets mis.')), findsOneWidget);
      expect(
        tester.getRect(daan).bottom,
        lessThan(tester.getRect(find.text('BESTAANDE GAST')).top),
      );
      expect(_daans(), 1);

      await _tap(tester, _key('guest-submit'));
      expect(daan, findsNothing);
      for (final text in [
        'Kies een rugnummer van 1 tot 99.',
        'Kies een positie.',
      ]) {
        final style = tester.widget<Text>(find.text(text)).style!;
        expect(style.color, AssistjeDesign.dangerText, reason: text);
        expect(style.fontWeight, FontWeight.w600, reason: text);
      }
    });

    testWidgets('HIG: tikvlakken, labels en contrast op het scherm en '
        'het gast-sheet', (tester) async {
      await _open(tester, size: const Size(390, 844));
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _tap(tester, _key('attendance-add-guest'));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await _closeSheet(tester, _key('guest-name'));

      handle.dispose();
    }, tags: 'a11y');

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE (320×568) met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        // Met een aanwezige gast: zijn chipje breekt in de legenda.
        await _open(tester, size: const Size(320, 568), textScale: scale);
        expect(tester.takeException(), isNull);
        await _walk(tester, () => expect(tester.takeException(), isNull));

        // Het gast-sheet: tot onderaan, dan weer dicht.
        await tester.scrollUntilVisible(
          _key('attendance-add-guest'),
          -300,
          scrollable: _scrollable,
        );
        await tester.pumpAndSettle();
        await _tap(tester, _key('attendance-add-guest'));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(_key('guest-submit'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _closeSheet(tester, _key('guest-name'));
      });
    }
  });

  group('naam en rondjes naast elkaar', () {
    // De inhoud van een rij is 66 smaller dan het scherm (kaart en marges):
    // op de SE (375) is er 309.
    testWidgets('vanaf 300 breed naast elkaar, daaronder eronder', (
      tester,
    ) async {
      await _open(tester, size: const Size(366, 800));
      expect(_beside(tester, 'player-37'), isTrue);
      await _open(tester, size: const Size(365, 800));
      expect(_beside(tester, 'player-37'), isFalse);
    });

    testWidgets('SE: naast elkaar; een lange naam, een gast met prullenbak '
        'en een lange vakantie gaan eronder, zonder afkappen', (tester) async {
      await _open(tester, data: _crowded(), size: const Size(375, 667));
      expect(tester.takeException(), isNull);
      expect(_beside(tester, 'player-37'), isTrue);
      for (final row in ['player-38', 'player-42', 'player-88']) {
        await tester.ensureVisible(_key('attendance-row-$row'));
        await tester.pumpAndSettle();
        expect(_beside(tester, row), isFalse, reason: row);
        _expectWhole(tester, row);
      }
      expect(_key('attendance-remove-player-88'), findsOneWidget);
    });

    testWidgets('Pro Max: ook de vakantie en de gast naast elkaar', (
      tester,
    ) async {
      await _open(tester, data: _crowded(), size: const Size(440, 956));
      for (final row in ['player-37', 'player-42', 'player-88']) {
        await tester.ensureVisible(_key('attendance-row-$row'));
        await tester.pumpAndSettle();
        expect(_beside(tester, row), isTrue, reason: row);
        _expectWhole(tester, row);
      }
    });

    for (final (name, size, scale) in [
      ('smal (360)', const Size(360, 640), 1.0),
      ('SE met grote tekst', const Size(375, 667), 3.12),
      ('Pro Max met grote tekst', const Size(440, 956), 3.12),
    ]) {
      testWidgets('$name: rondjes eronder, niets afgekapt of overgelopen', (
        tester,
      ) async {
        await _open(tester, data: _crowded(), size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        for (final row in [
          'player-37',
          'player-38',
          'player-42',
          'player-88',
        ]) {
          await tester.ensureVisible(_key('attendance-row-$row'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(_beside(tester, row), isFalse, reason: row);
          _expectWhole(tester, row);
        }
      });
    }
  });
}
