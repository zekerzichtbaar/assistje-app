import 'dart:convert';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/player_management/data/csv_file_picker.dart';
import 'package:assistje/features/player_management/presentation/widgets/person_tiles.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'pm_fixtures.dart';

// Spelersbeheer (`/players` en zijn vier sheets) in licht als stickers:
// geen eigen bord, wel de zes regels van het stickervel
// (`docs/slides/_archive/stijl-kern/ontwerp/Main.dc.html`). Donker blijft zoals het
// was.

const _index = 'GET /teams/3/players';
const _cream = Color(0xFFFFFDF4);

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _in(Finder of, Finder matching) =>
    find.descendant(of: of, matching: matching);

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

/// Start ingelogd als trainer van team 3 en opent `/players`; met [size]
/// op een ander toestel (3×), met [textScale] grotere tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? membership,
  Map<String, dynamic>? overview,
  void Function(FakeHttpAdapter http)? setup,
  bool dark = false,
  Size? size,
  double textScale = 1,
  List<Override> overrides = const [],
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership ?? PmFixtures.trainerMembership()],
    overrides: overrides,
    setup: (http) {
      http.on(_index, 200, overview ?? PmFixtures.overview());
      setup?.call(http);
    },
  );
  if (size != null) tester.view.physicalSize = size * 3;
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  container.read(routerProvider).go(AppRoutes.players);
  await pumpUntilFound(tester, _key('pm-teamlink-card'));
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

/// "Toevoegen" (de + in de topbar) opent de sheet.
Future<void> _openAdd(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('shell-actions')));
  await tester.pumpAndSettle();
  expect(_key('pm-add-tabs'), findsOneWidget);
}

/// De schaduw van de [AppCard] in (of op) [of]; licht: leeg = plat.
List<BoxShadow> _cardShadow(WidgetTester tester, Finder of) {
  final card = find
      .descendant(of: of, matching: find.byType(AppCard), matchRoot: true)
      .first;
  final lift = tester.widget<AnimatedContainer>(
    _in(card, find.byType(AnimatedContainer)).first,
  );
  return (lift.decoration! as BoxDecoration).boxShadow ?? const [];
}

void _expectLift(List<BoxShadow>? shadow, double depth) {
  expect(shadow, hasLength(1));
  expect(shadow!.single.color, AssistjeDesign.ink);
  expect(shadow.single.offset, Offset(depth, depth));
  expect(shadow.single.blurRadius, 0);
}

void _expectInk(BoxBorder? border) {
  final b = border! as Border;
  expect(b.top.color, AssistjeDesign.ink);
  expect(b.top.width, AssistjeDesign.stickerBorder);
}

BoxDecoration _box(WidgetTester tester, Finder finder) =>
    tester.widget<Container>(finder).decoration! as BoxDecoration;

void _expectCondLabel(WidgetTester tester, String text) {
  final style = tester.widget<Text>(find.text(text)).style!;
  expect(style.fontFamily, 'ArchivoNarrow');
  expect(style.fontSize, 12);
  expect(style.color, AssistjeDesign.ink);
}

/// Tailwind-tinten (`StatusColors`) en de oude rood-/grijsinkt: horen in
/// licht niet op het spelersbeheer (stickervel, regel 3: nooit rood).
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
  // `red700` is dezelfde kleur als `AssistjeDesign.dangerText` (de letter
  // van een veldfout en de prullenbak): die mag.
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

/// Elk icoon, ook een `PhosphorIcon` (een subklasse van [Icon]).
final _anyIcon = find.byWidgetPredicate((w) => w is Icon);

/// De sheet die nu open is (de bovenste [AppSheet]).
Finder get _sheet => find.byType(AppSheet).last;

/// Een kiezer die meteen een klein CSV-bestand teruggeeft.
class _FakePicker implements CsvFilePicker {
  @override
  Future<CsvFile?> pickCsv() async => (
    name: 'spelers.csv',
    bytes: Uint8List.fromList(utf8.encode('naam;positie\nAnna;MF\n')),
  );
}

/// Een speler die zelf de trainer is (Tom, `user_id` 3) in het middenveld.
Map<String, dynamic> _selfPlayer() => {
  ...PmFixtures.linda(isCaptain: false, abilities: const []),
  'id': 20,
  'user_id': 3,
  'name': 'Tom Trainer',
  'shirt_number': 10,
};

void main() {
  setUpAll(_loadFonts);

  group('spelersbeheer (licht)', () {
    testWidgets('18 van de kant, 14 tussen de blokken', (tester) async {
      await _open(tester);
      final link = tester.getRect(_key('pm-teamlink-card'));
      expect(link.left, 18);
      expect(link.right, 600 - 18);
      final trainers = tester.getRect(_key('pm-section-trainers'));
      expect(trainers.left, 18);
      expect(trainers.top - link.bottom, moreOrLessEquals(14));
      final other = tester.getRect(_key('pm-section-other'));
      final guests = tester.getRect(_key('pm-section-guests'));
      expect(guests.top - other.bottom, moreOrLessEquals(14));
    });

    testWidgets('teamlink-kaart: tikbare sticker met schaduw 4, veldgroen '
        'rondje met inkrand, inkt-pijltje', (tester) async {
      await _open(tester);
      final card = _key('pm-teamlink-card');
      _expectLift(_cardShadow(tester, card), 4);
      final disc = _box(tester, _key('pm-teamlink-disc'));
      expect(disc.color, AssistjeDesign.grass);
      _expectInk(disc.border);
      final title = tester.widget<Text>(find.text('Teamlink')).style!;
      expect(title.fontWeight, FontWeight.w700);
      expect(title.fontSize, 16);
    });

    testWidgets('ingetrokken teamlink: roze rondje, nooit rood', (
      tester,
    ) async {
      await _open(tester, overview: PmFixtures.overview(linkActive: false));
      final disc = _box(tester, _key('pm-teamlink-disc'));
      expect(disc.color, AssistjeDesign.chosenAbsent);
    });

    testWidgets('kaarten met tikbare spelers hebben schaduw, kaarten met '
        'alleen eigen knoppen liggen plat; knoppen zijn stickers van 44', (
      tester,
    ) async {
      await _open(tester);
      _expectLift(_cardShadow(tester, _key('pm-section-other')), 4);
      _expectLift(_cardShadow(tester, _key('pm-section-guests')), 4);
      // Alleen trainers zonder spelersprofiel en toeschouwers: plat.
      expect(_cardShadow(tester, _key('pm-section-trainers')), isEmpty);
      expect(_cardShadow(tester, _key('pm-section-spectators')), isEmpty);

      for (final key in [
        'pm-trainer-remove-60',
        'pm-spectator-resend-51',
        'pm-spectator-remove-51',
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
      // De prullenbak in `dangerText`, de bel in inkt.
      final trash = tester.widget<Icon>(
        _in(_key('pm-trainer-remove-60'), _anyIcon).first,
      );
      expect(trash.color, AssistjeDesign.dangerText);
      final bell = tester.widget<Icon>(
        _in(_key('pm-spectator-resend-51'), _anyIcon).first,
      );
      expect(bell.color, AssistjeDesign.ink);
      // Geen kale IconButtons meer op het scherm.
      expect(
        _in(_key('players-screen'), find.byType(IconButton)),
        findsNothing,
      );
    });

    testWidgets('rijen: naam 700 15, positie 13, stippellijnen', (
      tester,
    ) async {
      await _open(
        tester,
        overview: PmFixtures.overview(
          players: [
            PmFixtures.linda(),
            PmFixtures.kees(),
            {...PmFixtures.kees(), 'id': 14, 'name': 'Karel Kort'},
          ],
        ),
      );
      final name = tester.widget<Text>(find.text('Linda Lid')).style!;
      expect(name.fontWeight, FontWeight.w700);
      expect(name.fontSize, 15);
      final position = tester
          .widget<Text>(find.text('Centrale middenvelder'))
          .style!;
      expect(position.fontSize, 13);
      expect(
        _in(_key('pm-section-other'), find.byType(StickerDivider)),
        findsOneWidget,
      );
      // Het kopje met de telling komt uit [SectionCard] (core).
      expect(
        _in(_key('pm-section-other'), find.byType(SectionCard)),
        findsOneWidget,
      );
    });

    testWidgets('jouw rij: zon-gele sticker (ronding 12, schaduw 2, 2/6 '
        'van de rand) zonder "Jij"-label en zonder stippellijnen erom', (
      tester,
    ) async {
      await _open(tester);
      final self = _in(_key('pm-trainer-3'), _key('pm-self-row'));
      expect(self, findsOneWidget);
      final container = tester.widget<Container>(self);
      expect(
        container.margin,
        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      );
      final box = container.decoration! as BoxDecoration;
      expect(box.color, AssistjeDesign.sun);
      expect(box.borderRadius, BorderRadius.circular(12));
      _expectInk(box.border);
      _expectLift(box.boxShadow, 2);
      // De gele rij zegt het al; VoiceOver hoort het nog wel.
      expect(find.byType(YouTag), findsNothing);
      expect(
        _in(
          self,
          find.byWidgetPredicate(
            (w) => w is Text && (w.semanticsLabel ?? '').endsWith(', jij'),
          ),
        ),
        findsOneWidget,
      );
      // Tom (jij) en Anja direct onder elkaar: geen stippellijn ertussen.
      expect(
        _in(_key('pm-section-trainers'), find.byType(StickerDivider)),
        findsNothing,
      );
      // Anja is niet geel.
      expect(_in(_key('pm-trainer-60'), _key('pm-self-row')), findsNothing);
    });

    testWidgets('speel je zelf mee, dan is je spelersrij de gele sticker', (
      tester,
    ) async {
      await _open(
        tester,
        overview: PmFixtures.overview(
          players: [PmFixtures.linda(), _selfPlayer(), PmFixtures.kees()],
        ),
      );
      final self = find.ancestor(
        of: _key('pm-player-20'),
        matching: _key('pm-self-row'),
      );
      expect(self, findsOneWidget);
      expect(
        find.ancestor(of: _key('pm-player-12'), matching: _key('pm-self-row')),
        findsNothing,
      );
      expect(find.byType(YouTag), findsNothing);
      // Tom staat niet meer los bij de trainers (hij heeft een profiel).
      expect(_key('pm-trainer-3'), findsNothing);
      // Linda | Tom (geel) | Kees: geen stippellijnen rond de gele rij.
      expect(
        _in(_key('pm-section-other'), find.byType(StickerDivider)),
        findsNothing,
      );
    });

    testWidgets('kleuren: uitnodiging in soortkleuren met inkrand, '
        'aanvoerder perzik, geen rood, amber of grijze lijnen', (tester) async {
      await _open(tester);
      BoxDecoration dot(String row) =>
          _box(tester, _in(_key(row), _key('pm-invite-dot')));
      expect(dot('pm-player-12').color, AssistjeDesign.grass);
      expect(dot('pm-player-13').color, Colors.white);
      expect(dot('pm-spectator-51').color, AssistjeDesign.sun);
      _expectInk(dot('pm-spectator-51').border);
      // Het stipje van [AppAvatar] (wit omrand) wordt niet gebruikt.
      expect(_key('app-avatar-status'), findsNothing);

      final captain = tester.widget<StickerTag>(
        _in(_key('pm-captain-12'), find.byType(StickerTag)),
      );
      expect(captain.fill, AssistjeDesign.peach);

      _expectNoForbidden(tester, _key('players-screen'));
    });

    testWidgets('alleen-lezen: crème paneel met inkrand zonder schaduw', (
      tester,
    ) async {
      await _open(tester, membership: PmFixtures.trainerMembership(demo: true));
      final panel = _box(
        tester,
        _in(_key('pm-read-only'), _key('settings-notice-panel')),
      );
      expect(panel.color, _cream);
      _expectInk(panel.border);
      expect(panel.boxShadow, isNull);
      expect(_key('pm-trainer-remove-60'), findsNothing);
      // Toeschouwers en trainers liggen plat; de linies blijven tikbaar.
      _expectLift(_cardShadow(tester, _key('pm-section-other')), 4);
    });

    testWidgets('lege lijst: Daan in de lege staat, de enige Daan', (
      tester,
    ) async {
      await _open(
        tester,
        overview: PmFixtures.overview(
          players: const [],
          spectators: const [],
          trainers: [PmFixtures.tom()],
        ),
      );
      expect(_in(_key('pm-empty'), find.byType(DaanBubble)), findsOneWidget);
      expect(find.byType(DaanBubble), findsOneWidget);
    });

    testWidgets('beheer-sheet: naam in Archivo Black, delen met '
        'stippellijnen, schakelaars in platte kaarten, "Mag ook" als '
        'sectiekop', (tester) async {
      await _open(tester);
      await _tap(tester, _key('pm-player-12'));
      final sheet = _key('pm-manage-12');
      expect(sheet, findsOneWidget);

      final name = tester.widget<Text>(_key('pm-manage-name')).style!;
      expect(name.fontFamily, 'ArchivoBlack');
      expect(name.fontSize, 22);

      // Kop | knoppen | schakelaars.
      expect(
        find.descendant(
          of: sheet,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Padding &&
                w.padding == const EdgeInsets.symmetric(vertical: 14) &&
                w.child is StickerDivider,
          ),
        ),
        findsNWidgets(2),
      );

      final roles = _key('pm-manage-roles');
      expect(_cardShadow(tester, roles), isEmpty);
      expect(
        _in(_key('pm-toggle-captain'), find.byType(SettingsToggleRow)),
        findsOneWidget,
      );
      expect(_in(roles, find.byType(StickerDivider)), findsOneWidget);
      final abilities = _key('pm-manage-abilities');
      expect(tester.widget<SettingsSection>(abilities).title, 'Mag ook');
      expect(find.text('MAG OOK'), findsOneWidget);
      expect(_cardShadow(tester, _key('pm-manage-abilities-card')), isEmpty);
      expect(
        _in(_key('pm-manage-abilities-card'), find.byType(StickerDivider)),
        findsNWidgets(2),
      );
      // De schakelaars werken nog.
      expect(
        _in(_key('pm-toggle-ability-lineup'), find.byType(StickerSwitch)),
        findsOneWidget,
      );
      expect(find.byType(DaanBubble), findsNothing);
      _expectNoForbidden(tester, _sheet);
    });

    testWidgets('beheer-sheet zonder account: uitnodigen in een crème vlak '
        'met inkrand zonder schaduw, uitleg als paneel', (tester) async {
      await _open(tester);
      await _tap(tester, _key('pm-player-13'));
      final form = _box(tester, _key('pm-invite-form'));
      expect(form.color, _cream);
      _expectInk(form.border);
      expect(form.boxShadow, isNull);
      final notice = _box(
        tester,
        _in(_key('pm-trainer-no-account'), _key('settings-notice-panel')),
      );
      expect(notice.color, _cream);
      expect(_key('pm-toggle-trainer'), findsNothing);

      // Een fout e-mailadres: klein in dangerText 600 onder het veld.
      await tester.enterText(_key('pm-invite-email'), 'geen-adres');
      await _tap(tester, _key('pm-invite-send'));
      final error = tester.widget<Text>(
        find.text('Dit is geen geldig e-mailadres.'),
      );
      expect(error.style!.color, AssistjeDesign.dangerText);
      expect(error.style!.fontWeight, FontWeight.w600);
      _expectNoForbidden(tester, _sheet);
    });

    testWidgets('toevoegen: teamlink als tikbare sticker, labels cond 12, '
        'stippellijnen, vinkjes als stickervakjes, Toevoegen 52', (
      tester,
    ) async {
      await _open(tester);
      await _openAdd(tester);

      final link = _key('pm-add-open-teamlink');
      expect(tester.widget(link), isA<AppCard>());
      _expectLift(_cardShadow(tester, link), 4);

      _expectCondLabel(tester, 'NAAM');
      _expectCondLabel(tester, 'RUGNUMMER');
      _expectCondLabel(tester, 'POSITIE');
      // Naam | rugnummer en positie | vinkjes.
      expect(_in(_sheet, find.byType(StickerDivider)), findsNWidgets(2));
      for (final key in ['pm-add-guest', 'pm-add-invite', 'pm-add-consent']) {
        expect(tester.widget(_key(key)), isA<StickerCheckTile>(), reason: key);
      }
      expect(_in(_sheet, find.byType(CheckboxListTile)), findsNothing);
      expect(_in(_sheet, find.byType(TextButton)), findsNothing);
      expect(tester.getSize(_key('pm-add-submit')).height, 52);
      expect(find.byType(DaanBubble), findsNothing);

      // Veldfouten klein in dangerText 600, toestemming ook.
      await _tap(tester, _key('pm-add-submit'));
      final name = tester.widget<Text>(find.text('Vul een naam in.'));
      expect(name.style!.color, AssistjeDesign.dangerText);
      expect(name.style!.fontWeight, FontWeight.w600);
      await tester.enterText(_key('pm-add-name'), 'Nina Nieuw');
      await _tap(tester, _key('pm-add-submit'));
      final consent = tester.widget<Text>(
        find.text('Vink aan dat je toestemming hebt.'),
      );
      expect(consent.style!.color, AssistjeDesign.dangerText);
      _expectNoForbidden(tester, _sheet);

      // Trainer: naam | uitleg en e-mail.
      await tester.tap(find.text('TRAINER').last);
      await tester.pumpAndSettle();
      _expectCondLabel(tester, 'E-MAIL');
      expect(_in(_sheet, find.byType(StickerDivider)), findsOneWidget);
    });

    testWidgets('toevoegen: een formulierfout zegt Daan bovenin, de enige '
        'Daan in de sheet', (tester) async {
      await _open(
        tester,
        setup: (http) =>
            http.on('POST /teams/3/players', 500, {'message': 'Kapot.'}),
      );
      await _openAdd(tester);
      await tester.enterText(_key('pm-add-name'), 'Nina Nieuw');
      await _tap(tester, _key('pm-add-consent'));
      await _tap(tester, _key('pm-add-submit'));

      final daan = _key('pm-add-error');
      expect(_in(daan, find.byType(DaanBubble)), findsOneWidget);
      expect(_in(daan, find.text('Kapot.')), findsOneWidget);
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(
        tester.getRect(daan).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('NAAM')).top),
      );
    });

    testWidgets('CSV: kiezen en Annuleren als witte stickerknoppen, '
        'vinkjes als stickervakjes, uitleg als crème paneel, Importeren 52', (
      tester,
    ) async {
      await _open(tester);
      await _openAdd(tester);
      await _tap(tester, _in(_key('pm-add-tabs'), find.text('CSV')));

      expect(tester.widget(_key('pm-csv-pick')), isA<SecondaryButton>());
      expect(tester.widget(_key('pm-csv-cancel')), isA<SecondaryButton>());
      expect(tester.widget(_key('pm-csv-help-toggle')), isA<SecondaryButton>());
      for (final key in ['pm-csv-invites', 'pm-csv-consent']) {
        expect(tester.widget(_key(key)), isA<StickerCheckTile>(), reason: key);
      }
      expect(tester.getSize(_key('pm-csv-submit')).height, 52);
      expect(_in(_sheet, find.byType(TextButton)), findsNothing);

      await _tap(tester, _key('pm-csv-help-toggle'));
      final help = _box(tester, _key('pm-csv-help'));
      expect(help.color, _cream);
      _expectInk(help.border);
      expect(help.boxShadow, isNull);
      _expectNoForbidden(tester, _sheet);
    });

    testWidgets('CSV: een fout bij importeren zegt Daan bovenin', (
      tester,
    ) async {
      await _open(
        tester,
        overrides: [csvFilePickerProvider.overrideWithValue(_FakePicker())],
        setup: (http) =>
            http.on('POST /teams/3/players/import', 500, {'message': 'Kapot.'}),
      );
      await _openAdd(tester);
      await _tap(tester, _in(_key('pm-add-tabs'), find.text('CSV')));
      await _tap(tester, _key('pm-csv-pick'));
      await _tap(tester, _key('pm-csv-consent'));
      await _tap(tester, _key('pm-csv-submit'));

      final daan = _key('pm-csv-error');
      expect(_in(daan, find.byType(DaanBubble)), findsOneWidget);
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(
        tester.getRect(daan).bottom,
        lessThanOrEqualTo(tester.getRect(_key('pm-csv-pick')).top),
      );
    });

    testWidgets('bewerken: labels cond 12, stippellijnen, sterren zon-geel '
        'met inkrand, datum als crème veld, gast als stickervakje, '
        'Opslaan 52', (tester) async {
      await _open(tester);
      await _tap(tester, _key('pm-player-12'));
      await _tap(tester, _key('pm-manage-edit'));
      final form = _key('pm-edit-form');
      expect(form, findsOneWidget);

      for (final label in [
        'NAAM',
        'RUGNUMMER',
        'POSITIE',
        'STERKTE',
        'GEBOORTEDATUM',
        'E-MAIL',
      ]) {
        _expectCondLabel(tester, label);
      }
      expect(_in(form, find.byType(StickerDivider)), findsNWidgets(2));

      // Sterkte 4: vier gele sterren met inkrand, een lege.
      final filled = _in(
        _key('pm-edit-strength'),
        find.byWidgetPredicate(
          (w) => w is Icon && w.color == AssistjeDesign.sun,
        ),
      );
      expect(filled, findsNWidgets(4));

      final face = tester.widget<Material>(_key('pm-edit-birthdate'));
      expect(face.color, _cream);
      final shape = face.shape! as RoundedRectangleBorder;
      expect(shape.side.color, AssistjeDesign.ink);
      expect(shape.side.width, AssistjeDesign.stickerBorder);
      expect(shape.borderRadius, BorderRadius.circular(14));
      expect(tester.getSize(_key('pm-edit-birthdate')).height, 48);
      expect(_key('pm-edit-birthdate-clear'), findsOneWidget);

      expect(tester.widget(_key('pm-edit-guest')), isA<StickerCheckTile>());
      expect(tester.getSize(_key('pm-edit-save')).height, 52);
      expect(find.byType(DaanBubble), findsNothing);
      _expectNoForbidden(tester, _sheet);

      // Wissen haalt de datum weg.
      await _tap(tester, _key('pm-edit-birthdate-clear'));
      expect(find.text('Kies een datum'), findsOneWidget);
    });

    testWidgets('bewerken: een formulierfout zegt Daan bovenin; veldfouten '
        'klein in dangerText 600', (tester) async {
      final (_, http) = await _open(
        tester,
        setup: (http) =>
            http.on('PATCH /teams/3/players/12', 500, {'message': 'Kapot.'}),
      );
      await _tap(tester, _key('pm-player-12'));
      await _tap(tester, _key('pm-manage-edit'));
      await _tap(tester, _key('pm-edit-save'));

      final daan = _key('pm-edit-error');
      expect(_in(daan, find.byType(DaanBubble)), findsOneWidget);
      expect(_in(daan, find.text('Kapot.')), findsOneWidget);
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(
        tester.getRect(daan).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('NAAM')).top),
      );

      http.on('PATCH /teams/3/players/12', 422, {
        'message': 'Ongeldig.',
        'errors': {
          'strength': ['Kies 1 tot 5.'],
          'birthdate': ['Die datum kan niet.'],
        },
      });
      await _tap(tester, _key('pm-edit-save'));
      expect(_key('pm-edit-error'), findsNothing);
      for (final text in ['Kies 1 tot 5.', 'Die datum kan niet.']) {
        final error = tester.widget<Text>(find.text(text));
        expect(error.style!.color, AssistjeDesign.dangerText, reason: text);
        expect(error.style!.fontWeight, FontWeight.w600, reason: text);
      }
    });

    testWidgets('HIG: tikvlakken, labels en contrast op het scherm en de '
        'sheets (390×844)', (tester) async {
      await _open(tester, size: const Size(390, 844));
      final handle = tester.ensureSemantics();
      Future<void> audit() async {
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      await audit();

      await _openAdd(tester);
      await audit();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await _tap(tester, _key('pm-player-12'));
      await audit();
      await _tap(tester, _key('pm-manage-edit'));
      await audit();
      handle.dispose();
    }, tags: 'a11y');

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE (320×568) met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        await _open(tester, size: const Size(320, 568), textScale: scale);
        expect(tester.takeException(), isNull);

        // Het scherm tot onderaan.
        final list = _in(_key('players-screen'), find.byType(Scrollable)).first;
        await tester.scrollUntilVisible(
          _key('pm-spectator-51'),
          200,
          scrollable: list,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Toevoegen: speler, trainer en CSV tot onderaan.
        await _openAdd(tester);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(_key('pm-add-submit'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final csv = _in(_key('pm-add-tabs'), find.text('CSV'));
        await tester.ensureVisible(csv);
        await tester.pumpAndSettle();
        await tester.tap(csv);
        await tester.pumpAndSettle();
        await tester.ensureVisible(_key('pm-csv-help-toggle'));
        await tester.pumpAndSettle();
        await tester.tap(_key('pm-csv-help-toggle'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(_key('pm-csv-cancel'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(_key('pm-csv-cancel'));
        await tester.pumpAndSettle();

        // Beheer en bewerken.
        await tester.scrollUntilVisible(
          _key('pm-player-12'),
          -200,
          scrollable: list,
        );
        await _tap(tester, _key('pm-player-12'));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(_key('pm-toggle-ability-fines'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(_key('pm-manage-edit'));
        await tester.pumpAndSettle();
        await tester.tap(_key('pm-manage-edit'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(_key('pm-edit-save'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('spelersbeheer (donker)', () {
    testWidgets('de oude vorm: 12 van de kant, kaarten met kop, kale '
        'icoonknoppen, het stipje van de avatar', (tester) async {
      await _open(tester, dark: true);
      expect(tester.getRect(_key('pm-teamlink-card')).left, 12);
      final link = tester.getRect(_key('pm-teamlink-card'));
      final trainers = tester.getRect(_key('pm-section-trainers'));
      expect(trainers.top - link.bottom, moreOrLessEquals(12));
      for (final key in [
        'pm-section-trainers',
        'pm-section-other',
        'pm-section-spectators',
      ]) {
        expect(
          _in(_key(key), find.byType(SectionCard)),
          findsOneWidget,
          reason: key,
        );
      }
      expect(tester.widget(_key('pm-trainer-remove-60')), isA<IconButton>());
      expect(
        _in(_key('players-screen'), find.byType(StickerIconButton)),
        findsNothing,
      );
      expect(_key('pm-self-row'), findsNothing);
      expect(find.byType(YouTag), findsNothing);
      expect(_key('pm-invite-dot'), findsNothing);
      expect(_key('app-avatar-status'), findsWidgets);
      expect(_key('pm-teamlink-disc'), findsNothing);

      final t = AssistjeTokens.of(tester.element(_key('players-screen')));
      final captain = tester.widget<StickerTag>(
        _in(_key('pm-captain-12'), find.byType(StickerTag)),
      );
      expect(captain.fill, t.primary);
      // Jezelf houdt het oude "jij"-labeltje.
      expect(_in(_key('pm-trainer-3'), find.byType(PmBadge)), findsOneWidget);
    });

    testWidgets('sheets: de oude vorm (geen stippellijnen, vinkjes, rode '
        'regel bij een fout)', (tester) async {
      await _open(
        tester,
        dark: true,
        setup: (http) =>
            http.on('POST /teams/3/players', 500, {'message': 'Kapot.'}),
      );
      await _openAdd(tester);
      expect(_in(_sheet, find.byType(StickerDivider)), findsNothing);
      expect(_in(_sheet, find.byType(CheckboxListTile)), findsNWidgets(3));
      expect(find.text('Naam'), findsOneWidget);
      expect(find.text('NAAM'), findsNothing);
      expect(tester.widget(_key('pm-add-open-teamlink')), isA<TextButton>());
      expect(tester.widget(_key('pm-add-submit')), isA<PrimaryButton>());

      await tester.enterText(_key('pm-add-name'), 'Nina Nieuw');
      await _tap(tester, _key('pm-add-consent'));
      await _tap(tester, _key('pm-add-submit'));
      final error = tester.widget<Text>(_key('pm-add-error'));
      expect(error.style!.color, StatusColors.red600);
      expect(find.byType(DaanBubble), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await _tap(tester, _key('pm-player-12'));
      expect(_key('pm-manage-roles'), findsNothing);
      expect(
        _in(_key('pm-toggle-captain'), find.byType(SettingsToggleRow)),
        findsNothing,
      );
      expect(find.byType(SettingsSection), findsNothing);
      await _tap(tester, _key('pm-manage-edit'));
      expect(_key('pm-edit-form'), findsNothing);
      expect(tester.widget(_key('pm-edit-birthdate')), isA<OutlinedButton>());
      expect(tester.widget(_key('pm-edit-save')), isA<PrimaryButton>());
    });
  });
}
