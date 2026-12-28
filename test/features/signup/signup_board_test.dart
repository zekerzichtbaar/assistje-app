import 'dart:convert';

import 'package:assistje/app.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/presenter.dart';
import 'package:assistje/core/widgets/sticker_icon_button.dart';
import 'package:assistje/features/auth/presentation/widgets/door_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';
import 'signup_fixtures.dart';

const _options = 'GET /signup';
const _clubs = 'GET /signup/clubs';
const _existing = 'GET /signup/existing';
const _submit = 'POST /signup';

/// De echte fonts (Figtree, Archivo), zodat de maten kloppen met het bord.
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

/// Start de app uitgelogd op een iPhone van het bord (390×844) of een SE,
/// gaat naar [location] (standaard `/aanmelden`) en wacht op [until].
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  String location = AppRoutes.signup,
  Finder? until,
  bool dark = false,
  Size size = const Size(390, 844),
  double top = 47,
  double bottom = 34,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3
    ..padding = FakeViewPadding(top: top * 3, bottom: bottom * 3)
    ..viewPadding = FakeViewPadding(top: top * 3, bottom: bottom * 3);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  final backend = TestBackend();
  await backend.init();
  backend.http.on('GET /me', 200, ApiFixtures.meResponse());
  if (setup != null) {
    setup(backend.http);
  } else {
    backend.http
      ..on(_options, 200, SignupFixtures.options())
      ..on(_clubs, 200, SignupFixtures.clubs(more: 2))
      ..on(_existing, 200, SignupFixtures.existing(found: false))
      ..on(_submit, 202, SignupFixtures.sent());
  }
  final container = backend.container();
  addTearDown(container.dispose);
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(tester, find.byKey(const Key('login-email')));
  container.read(routerProvider).go(location);
  await pumpUntilFound(
    tester,
    until ?? find.text('Voor welk team ben jij trainer?'),
  );
  await tester.pumpAndSettle();
  return (container, backend.http);
}

/// Hockey uit de link: geen sportchips.
Future<(ProviderContainer, FakeHttpAdapter)> _openHockey(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double top = 47,
  double bottom = 34,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
}) => _open(
  tester,
  location: AppRoutes.signupLink(sport: 'hockey'),
  until: find.byKey(const Key('signup-club-search')),
  size: size,
  top: top,
  bottom: bottom,
  textScale: textScale,
  setup: (http) {
    http
      ..on(_options, 200, SignupFixtures.options(sport: 'hockey'))
      ..on(_submit, 202, SignupFixtures.sent());
    setup?.call(http);
  },
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, Key key, String text) async {
  await tester.enterText(find.byKey(key), text);
  await tester.pump();
}

Future<void> _agree(WidgetTester tester) async {
  await _tap(tester, find.byKey(const Key('signup-consent')));
  await _tap(tester, find.byKey(const Key('signup-terms')));
}

/// Hockey: club zelf intikken (subscherm), team, en tot op de stap "jij".
Future<void> _hockeyToYou(WidgetTester tester) async {
  await _tap(tester, find.byKey(const Key('signup-club-not-listed')));
  await _type(tester, const Key('signup-club-name'), 'HC Proef');
  await _tap(tester, find.byKey(const Key('signup-club-done')));
  await _type(tester, const Key('signup-designation'), 'Heren 3');
  await _tap(tester, find.byKey(const Key('signup-next')));
  expect(find.text('Wie ben jij?'), findsOneWidget);
}

/// Hockey tot op de trainingsstap.
Future<void> _hockeyToTrainings(WidgetTester tester) async {
  await _hockeyToYou(tester);
  await _type(tester, const Key('signup-name'), 'Sanne');
  await _type(tester, const Key('signup-email'), 'sanne@example.com');
  await _agree(tester);
  await _tap(tester, find.byKey(const Key('signup-next')));
  expect(find.text('Wanneer trainen jullie?'), findsOneWidget);
  // Er staat geen dag vooraf aan: de trainer kiest dinsdag.
  await _tap(tester, find.byKey(const ValueKey('signup-day-2')));
}

BoxDecoration _decoration(WidgetTester tester, Finder finder) =>
    tester.widget<Container>(finder).decoration! as BoxDecoration;

BoxDecoration _animated(WidgetTester tester, Finder finder) =>
    tester.widget<AnimatedContainer>(finder).decoration! as BoxDecoration;

void _expectInkBorder(BoxDecoration decoration) {
  final border = decoration.border! as Border;
  expect(border.top.color, AssistjeDesign.ink);
  expect(border.top.width, AssistjeDesign.stickerBorder);
}

List<BoxShadow> _shadow(double depth) => [
  BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, depth)),
];

/// De grond (`DoorFieldPainter`), de kaart en het lichte thema van de deur
/// (ook als de app donker is).
void _expectDoor(WidgetTester tester, {double width = 390}) {
  final ground = find.byKey(const Key('door-ground'));
  expect(ground, findsOneWidget);
  expect(tester.widget<CustomPaint>(ground).painter, isA<DoorFieldPainter>());
  // Vast: de grond scrolt niet mee, de kaart wel.
  expect(
    find.ancestor(of: ground, matching: find.byType(Scrollable)),
    findsNothing,
  );
  final card = find.byKey(const Key('door-card'));
  expect(card, findsOneWidget);
  expect(
    find.ancestor(of: card, matching: find.byType(Scrollable)),
    findsOneWidget,
  );

  // Kaart: wit, inkrand 1,5, ronding 24, kaartschaduw, 18 van de zijkanten.
  final cardDeco = _decoration(tester, card);
  expect(cardDeco.color, Colors.white);
  _expectInkBorder(cardDeco);
  expect(cardDeco.borderRadius, BorderRadius.circular(24));
  expect(cardDeco.boxShadow, _shadow(3));
  final cardRect = tester.getRect(card);
  expect(cardRect.left, 18);
  expect(cardRect.right, width - 18);
  expect(Theme.of(tester.element(card)).brightness, Brightness.light);

  // Daan (compact) ligt boven de kaart, zonder merknaam.
  final daan = find.byKey(const Key('door-logo'));
  expect(daan, findsOneWidget);
  expect(find.byKey(const Key('door-brand')), findsNothing);
}

/// De knop linksboven: de witte stickerknop met schaduw, tikvlak 44.
void _expectCornerButton(WidgetTester tester, Key key) {
  final button = find.byKey(key);
  expect(tester.getSize(button), const Size(44, 44));
  final face = _animated(
    tester,
    find.descendant(
      of: find.byType(StickerIconButton),
      matching: find.byType(AnimatedContainer),
    ),
  );
  expect(face.color, Colors.white);
  _expectInkBorder(face);
  expect(face.boxShadow, _shadow(2));
}

/// De hoofdknop: inkt met veldgroene letters en knopschaduw, ≥ 54 hoog.
Finder _buttonFace(Finder button) => find.descendant(
  of: button,
  matching: find.byKey(const Key('door-button-face')),
);

void _expectInkButton(WidgetTester tester, Finder button) {
  final face = _buttonFace(button);
  final deco = _animated(tester, face);
  expect(deco.color, AssistjeDesign.sun);
  expect(deco.borderRadius, BorderRadius.circular(27));
  expect(deco.boxShadow, _shadow(2));
  expect(tester.getSize(face).height, greaterThanOrEqualTo(54));
}

/// Een link: tikvlak van minstens 44.
void _expectLink(WidgetTester tester, Finder link) {
  final rect = tester.getRect(
    find.descendant(of: link, matching: find.byType(GestureDetector)),
  );
  expect(rect.height, greaterThanOrEqualTo(44));
}

Finder _panelFace(Finder panel) => find.descendant(
  of: panel,
  matching: find.byKey(const Key('join-panel-face')),
);

/// Een tikbaar vlak: wit, inkrand, ronding 14, knopschaduw, minstens 52.
void _expectTappablePanel(WidgetTester tester, Finder panel) {
  final face = _panelFace(panel);
  final deco = _animated(tester, face);
  expect(deco.color, Colors.white);
  _expectInkBorder(deco);
  expect(deco.borderRadius, BorderRadius.circular(14));
  expect(deco.boxShadow, _shadow(2));
  expect(tester.getSize(face).height, greaterThanOrEqualTo(52));
}

Finder _stickerFace(Finder sticker) => find.descendant(
  of: sticker,
  matching: find.byKey(const Key('signup-sticker-face')),
);

/// Een tikbare sticker (dag, tijd, bron, kopieerregel).
void _expectSticker(
  WidgetTester tester,
  Finder sticker, {
  Color color = Colors.white,
  double depth = 2,
}) {
  final face = _stickerFace(sticker);
  final deco = _animated(tester, face);
  expect(deco.color, color);
  _expectInkBorder(deco);
  expect(deco.boxShadow, _shadow(depth));
  expect(tester.getSize(face).height, greaterThanOrEqualTo(44));
}

/// Ingedrukt schuift [face] [depth] recht naar beneden in zijn schaduw;
/// daarna laat hij los (en doet de tik zijn werk).
Future<void> _expectPressSlides(
  WidgetTester tester,
  Finder face,
  double depth,
) async {
  final gesture = await tester.startGesture(tester.getCenter(face));
  await tester.pumpAndSettle();
  final pressed = tester.widget<AnimatedContainer>(face);
  expect((pressed.decoration! as BoxDecoration).boxShadow, isNull);
  expect(pressed.transform, Matrix4.translationValues(0, depth, 0));
  await gesture.up();
  await tester.pumpAndSettle();
}

/// [text] staat in een Daan-notitie: zijn gezichtje en een crème ballon met
/// inkrand, zonder schaduw en zonder rood vlak.
void _expectDaanNote(WidgetTester tester, String text, {bool error = false}) {
  final textFinder = find.text(text);
  expect(textFinder, findsOneWidget);
  final bubble = find.ancestor(
    of: textFinder,
    matching: find.byKey(const Key('door-note-bubble')),
  );
  final deco = _decoration(tester, bubble);
  expect(deco.color, const Color(0xFFFFFEFA));
  expect(deco.boxShadow, isNull);
  _expectInkBorder(deco);
  final note = find.ancestor(of: bubble, matching: find.byType(DoorBoardNote));
  expect(
    find.descendant(of: note, matching: find.byType(PresenterFace)),
    findsOneWidget,
  );
  expect(
    tester.widget<Text>(textFinder).style!.color,
    error ? AssistjeDesign.dangerText : AssistjeDesign.ink,
  );
}

/// Een veld van de deur: [label] (cond 13, hoofdletters) 6 boven het veld,
/// crème met inkrand 1,5 en ronding 14, minstens 52 hoog, geen zwevend
/// label en geen rode fouttekst in het veld.
void _expectField(WidgetTester tester, Key key, String label, {String? hint}) {
  final labelFinder = find.text(label);
  expect(labelFinder, findsOneWidget);
  final labelText = tester.widget<Text>(labelFinder);
  expect(labelText.style!.fontFamily, 'ArchivoNarrow');
  expect(labelText.style!.fontSize, 13);
  final field = find.byKey(key);
  expect(tester.getRect(field).top - tester.getRect(labelFinder).bottom, 6);
  final decoration = tester.widget<TextField>(field).decoration!;
  expect(decoration.labelText, isNull);
  expect(decoration.errorText, isNull);
  expect(decoration.fillColor, const Color(0xFFFFFEFA));
  final border = decoration.enabledBorder! as OutlineInputBorder;
  expect(border.borderSide.color, AssistjeDesign.ink);
  expect(border.borderSide.width, AssistjeDesign.stickerBorder);
  expect(border.borderRadius, BorderRadius.circular(14));
  expect(tester.getSize(field).height, greaterThanOrEqualTo(52));
  if (hint != null) expect(decoration.hintText, hint);
}

/// Stap 1 (sport, club en team) volgens de deur.
void _expectTeamStep(WidgetTester tester) {
  _expectDoor(tester);
  expect(
    tester.getSize(find.byKey(const Key('door-logo'))),
    const Size(104, 104),
  );
  expect(find.byKey(const ValueKey('signup-step-team')), findsOneWidget);
  _expectCornerButton(tester, const Key('signup-close'));

  // Voortgang in cond, hoofdletters, met een veldgroene stickerbalk.
  final progress = tester.widget<Text>(find.text('STAP 1 VAN 3'));
  expect(progress.style!.fontFamily, 'ArchivoNarrow');

  // Kop Archivo Black 24 (alleen de vraag), de uitleg eronder in Figtree.
  final heading = tester.widget<Text>(
    find.text('Voor welk team ben jij trainer?'),
  );
  expect(heading.style!.fontFamily, 'ArchivoBlack');
  expect(heading.style!.fontSize, 24);
  expect(find.text('Zo zien je spelers het team straks.'), findsOneWidget);
  // Daan praat (regel 6), in de kaart: geen losse Daan met gele ballon meer.
  _expectDaanNote(
    tester,
    'Hoi, ik ben Daan! Kies je sport en club, en vul je team in. Dan zet '
    'ik alles voor je klaar.',
  );
  expect(find.byType(PresenterSays), findsNothing);

  // De sporten zijn witte stickerchips, ook "Andere sport".
  for (final sport in ['football', 'volleyball', 'hockey', 'other']) {
    _expectSticker(
      tester,
      find.byKey(ValueKey('signup-sport-$sport')),
      depth: 1,
    );
  }
}

void main() {
  setUpAll(_loadFonts);

  group('deur Aanmelden', () {
    testWidgets('stap 1 op de deur van het bord', (tester) async {
      await _open(tester);
      _expectTeamStep(tester);
    });

    testWidgets('in het donkere thema precies hetzelfde', (tester) async {
      await _open(tester, dark: true);
      _expectTeamStep(tester);
    });

    testWidgets('sport en club kiezen: stickers die in hun schaduw schuiven', (
      tester,
    ) async {
      await _open(tester);
      final football = find.byKey(const ValueKey('signup-sport-football'));
      await _expectPressSlides(tester, _stickerFace(football), 1);

      // Losgelaten: gekozen (zon-geel), en het zoekveld in dezelfde kaart.
      _expectSticker(tester, football, color: AssistjeDesign.sun, depth: 1);
      expect(find.byKey(const ValueKey('signup-step-team')), findsOneWidget);
      _expectDoor(tester);
      _expectCornerButton(tester, const Key('signup-close'));
      _expectField(
        tester,
        const Key('signup-club-search'),
        'ZOEK JE CLUB',
        hint: 'Clubnaam of plaats',
      );

      await _type(tester, const Key('signup-club-search'), 'vogel');
      await tester.pump(const Duration(milliseconds: 300));
      await pumpUntilFound(
        tester,
        find.byKey(const ValueKey('signup-club-412')),
      );
      final club = find.byKey(const ValueKey('signup-club-412'));
      _expectTappablePanel(tester, club);
      _expectTappablePanel(
        tester,
        find.byKey(const ValueKey('signup-club-413')),
      );
      // De plaats in `muted`, het beginletterrondje crème met inkrand.
      expect(
        tester.widget<Text>(find.text('Scherpenzeel')).style!.color,
        DoorBoardColors.muted,
      );
      // Daan zegt dat er meer is.
      _expectDaanNote(tester, 'Nog 2 clubs. Typ verder om je club te vinden.');
      _expectLink(tester, find.byKey(const Key('signup-club-not-listed')));

      await _expectPressSlides(tester, _panelFace(club), 2);
      // De club als tikbaar vlak met "Je club" erboven; Daan noemt hem.
      _expectTappablePanel(
        tester,
        find.byKey(const Key('signup-club-chosen-panel')),
      );
      expect(find.text('JE CLUB'), findsOneWidget);
      expect(find.text('Scherpenzeel · Andere club'), findsOneWidget);
      _expectDaanNote(
        tester,
        'Top, Valleivogels! Nu nog je elftal. Zoals het bij de club heet, '
        'bijvoorbeeld 3, JO17-1 of Zaterdag 2',
      );
      _expectField(
        tester,
        const Key('signup-designation'),
        'ELFTAL',
        hint: '3',
      );
      _expectInkButton(tester, find.byKey(const Key('signup-next')));
    });

    testWidgets('trainingen: dagen en tijden zijn stickers, de dag lila', (
      tester,
    ) async {
      await _openHockey(tester);
      await _hockeyToTrainings(tester);
      _expectDoor(tester);

      // Dinsdag staat aan (zon-geel), donderdag niet (wit); beide met
      // schaduw 2 en een tikvlak van een zevende van de kaart (≥ 44).
      final tuesday = find.byKey(const ValueKey('signup-day-2'));
      final thursday = find.byKey(const ValueKey('signup-day-4'));
      _expectSticker(tester, tuesday, color: AssistjeDesign.sun, depth: 1);
      _expectSticker(tester, thursday, depth: 1);
      expect(tester.getSize(thursday).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(thursday).height, greaterThanOrEqualTo(44));
      expect(find.byKey(const ValueKey('signup-slot-4')), findsNothing);

      await _expectPressSlides(tester, _stickerFace(thursday), 1);
      _expectSticker(tester, thursday, color: AssistjeDesign.sun, depth: 1);
      expect(find.byKey(const ValueKey('signup-slot-4')), findsOneWidget);

      // De dag zelf informeert: lila (training), inkrand, geen schaduw.
      final slot = _decoration(
        tester,
        find.byKey(const ValueKey('signup-slot-2')),
      );
      expect(slot.color, AssistjeDesign.lilac);
      _expectInkBorder(slot);
      expect(slot.boxShadow, isNull);
      expect(find.text('DINSDAG'), findsOneWidget);

      // De tijden zijn tikbare stickers, de cijfers in Archivo Black.
      final start = find.byKey(const ValueKey('signup-start-2'));
      _expectSticker(tester, start);
      expect(
        tester
            .widget<Text>(
              find.descendant(of: start, matching: find.text('19:30')),
            )
            .style!
            .fontFamily,
        'ArchivoBlack',
      );
      final pressStart = await tester.startGesture(
        tester.getCenter(_stickerFace(start)),
      );
      await tester.pumpAndSettle();
      final pressed = tester.widget<AnimatedContainer>(_stickerFace(start));
      expect((pressed.decoration! as BoxDecoration).boxShadow, isNull);
      expect(pressed.transform, Matrix4.translationValues(0, 2, 0));
      await pressStart.cancel();
      await tester.pumpAndSettle();

      // Het veld van de dag met het label erboven.
      expect(find.text('ZAAL OF VELD (OPTIONEEL)'), findsNWidgets(2));
      final venue = tester.widget<TextField>(
        find.byKey(const ValueKey('signup-venue-2')),
      );
      expect(venue.decoration!.labelText, isNull);
      expect(venue.decoration!.fillColor, const Color(0xFFFFFEFA));

      _expectInkButton(
        tester,
        find.byKey(const Key('signup-trainings-continue')),
      );
    });

    testWidgets('jij: velden en vinkjes als stickers', (tester) async {
      await _openHockey(tester);
      await _hockeyToYou(tester);
      _expectField(tester, const Key('signup-name'), 'JE NAAM');
      _expectField(
        tester,
        const Key('signup-email'),
        'E-MAILADRES',
        hint: 'naam@voorbeeld.nl',
      );
      _expectDaanNote(
        tester,
        'Leuk, HC Proef Heren 3! Met je e-mailadres kom je straks binnen, '
        'een wachtwoord heb je niet nodig.',
      );
      // "Hoe ken je Assistje?" vraagt Daan later op "Aan de slag".
      expect(find.byKey(const ValueKey('signup-source-daan')), findsNothing);

      // Vinkje: wit vakje met inkrand en schaduw 2, aangevinkt veldgroen.
      final consent = find.byKey(const Key('signup-consent'));
      final box = find.descendant(
        of: consent,
        matching: find.byKey(const Key('signup-check-box')),
      );
      var deco = _animated(tester, box);
      expect(deco.color, Colors.white);
      _expectInkBorder(deco);
      expect(deco.boxShadow, _shadow(1));
      expect(tester.getSize(consent).height, greaterThanOrEqualTo(44));
      await _tap(tester, consent);
      deco = _animated(tester, box);
      expect(deco.color, AssistjeDesign.grass);
      expect(
        tester.getSemantics(consent),
        isSemantics(isChecked: true, hasCheckedState: true),
      );

      for (final key in ['signup-terms-link', 'signup-privacy-link']) {
        _expectLink(tester, find.byKey(Key(key)));
      }
      _expectInkButton(tester, find.byKey(const Key('signup-next')));
    });

    testWidgets('fouten: Daan zegt het tussen veld en knop, nooit rood', (
      tester,
    ) async {
      final (_, http) = await _openHockey(tester);
      await _hockeyToYou(tester);

      await _type(tester, const Key('signup-name'), 'Sanne');
      await _type(tester, const Key('signup-email'), 'sanne@ex');
      await tester.pumpAndSettle();
      const invalid = 'Vul een geldig e-mailadres in.';
      // Not while you are still typing (B-023), only after leaving the field.
      expect(find.text(invalid), findsNothing);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      _expectDaanNote(tester, invalid, error: true);
      final errorRect = tester.getRect(find.text(invalid));
      expect(
        errorRect.top,
        greaterThan(
          tester.getRect(find.byKey(const Key('signup-email'))).bottom,
        ),
      );
      expect(
        errorRect.bottom,
        lessThan(
          tester.getRect(_buttonFace(find.byKey(const Key('signup-next')))).top,
        ),
      );
      // Geen rode rand in of om het veld.
      final field = tester.widget<TextField>(
        find.byKey(const Key('signup-email')),
      );
      expect(field.decoration!.errorText, isNull);

      // Een fout van de server bij versturen: tussen de dag en de knop.
      http.on(_submit, 429, SignupFixtures.throttled());
      await _type(tester, const Key('signup-email'), 'sanne@example.com');
      expect(find.text(invalid), findsNothing);
      await _agree(tester);
      await _tap(tester, find.byKey(const Key('signup-next')));
      await _tap(tester, find.byKey(const ValueKey('signup-day-2')));
      await _tap(tester, find.byKey(const Key('signup-trainings-continue')));
      const throttled =
          'Je hebt het al een paar keer geprobeerd. Wacht even en probeer het '
          'dan opnieuw.';
      _expectDaanNote(tester, throttled, error: true);
      final throttledRect = tester.getRect(find.text(throttled));
      expect(
        throttledRect.top,
        greaterThan(
          tester.getRect(find.byKey(const ValueKey('signup-slot-2'))).bottom,
        ),
      );
      expect(
        throttledRect.bottom,
        lessThan(
          tester
              .getRect(
                _buttonFace(find.byKey(const Key('signup-trainings-continue'))),
              )
              .top,
        ),
      );
    });

    testWidgets('verstuurd: het codescherm met Daan, het adres als tekst', (
      tester,
    ) async {
      await _openHockey(tester);
      await _hockeyToTrainings(tester);
      await _tap(tester, find.byKey(const Key('signup-trainings-continue')));
      await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));
      await tester.pumpAndSettle();

      _expectDoor(tester);
      _expectCornerButton(tester, const Key('signup-code-back'));
      expect(find.text('Valleivogels 3 staat klaar'), findsOneWidget);
      _expectDaanNote(
        tester,
        'Het staat! Ik heb je een code van zes cijfers gemaild. Vul hem '
        'hieronder in, dan ben je binnen. Niets ontvangen? Kijk in je spam.',
      );
      // Only text: with a border it looked like a field to fill in.
      expect(
        _panelFace(find.byKey(const Key('signup-code-email'))),
        findsNothing,
      );
      _expectInkButton(
        tester,
        find.ancestor(
          of: find.text('Inloggen'),
          matching: find.byType(DoorBoardButton),
        ),
      );
      expect(find.byKey(const Key('login-code-open-mail')), findsOneWidget);
    });

    testWidgets('laden mislukt en andere sport: dezelfde deur', (tester) async {
      await _open(
        tester,
        until: find.byKey(const ValueKey('signup-load-error')),
        setup: (http) => http.on(_options, 500, {'message': 'Server Error'}),
      );
      _expectDoor(tester);
      _expectCornerButton(tester, const Key('join-close'));
      expect(find.text('Aanmelden lukt nu niet'), findsOneWidget);
      _expectDaanNote(tester, 'Er ging iets mis. Probeer het opnieuw.');
      _expectInkButton(
        tester,
        find.ancestor(
          of: find.text('Opnieuw'),
          matching: find.byType(DoorBoardButton),
        ),
      );
    });

    testWidgets('andere sport: velden en Daans voetnoot op de deur', (
      tester,
    ) async {
      await _open(tester);
      await _tap(tester, find.byKey(const ValueKey('signup-sport-other')));
      expect(find.text('Welke sport doen jullie?'), findsOneWidget);
      _expectDoor(tester);
      _expectCornerButton(tester, const Key('signup-back'));
      _expectField(tester, const Key('signup-other-sport'), 'JE SPORT');
      _expectField(tester, const Key('signup-other-club'), 'CLUBNAAM');
      _expectDaanNote(
        tester,
        'Er komt nu nog geen team in de app. We nemen contact op zodra jouw sport '
        'erbij komt.',
      );
      _expectInkButton(tester, find.byKey(const Key('signup-other-submit')));
    });

    testWidgets('HIG: tikvlakken, labels en contrast op stap 1', (
      tester,
    ) async {
      await _open(tester);
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _tap(tester, find.byKey(const ValueKey('signup-sport-football')));
      await _type(tester, const Key('signup-club-search'), 'vogel');
      await tester.pump(const Duration(milliseconds: 300));
      await pumpUntilFound(
        tester,
        find.byKey(const ValueKey('signup-club-412')),
      );
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      // VoiceOver leest de clubrij als één knop met naam en plaats.
      final node = tester.getSemantics(
        find.byKey(const ValueKey('signup-club-412')),
      );
      expect(node.label, contains('Valleivogels'));
      expect(node.label, contains('Scherpenzeel'));
      expect(node, isSemantics(isButton: true));

      // Elke sportchip is een eigen knop; de gekozen staat aan.
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('signup-sport-football')),
        ),
        isSemantics(isButton: true, isSelected: true, label: 'Voetbal'),
      );

      // De gekozen club en het elftal op dezelfde kaart.
      await _tap(tester, find.byKey(const ValueKey('signup-club-412')));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      final chosen = tester.getSemantics(
        find.byKey(const Key('signup-club-chosen-panel')),
      );
      expect(chosen.label, contains('Valleivogels'));
      expect(chosen, isSemantics(isButton: true));
      handle.dispose();
    }, tags: 'a11y');

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE (320×568) met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        await _open(
          tester,
          size: const Size(320, 568),
          top: 20,
          bottom: 0,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        _expectDoor(tester, width: 320);

        await _tap(tester, find.byKey(const ValueKey('signup-sport-football')));
        expect(tester.takeException(), isNull);
        await _type(tester, const Key('signup-club-search'), 'vogel');
        await tester.pump(const Duration(milliseconds: 300));
        await pumpUntilFound(
          tester,
          find.byKey(const ValueKey('signup-club-412')),
        );
        expect(tester.takeException(), isNull);

        await _tap(tester, find.byKey(const ValueKey('signup-club-412')));
        await _type(tester, const Key('signup-designation'), '3');
        await _tap(tester, find.byKey(const Key('signup-next')));
        expect(tester.takeException(), isNull);

        await _type(tester, const Key('signup-name'), 'Sanne de Vries');
        await _type(tester, const Key('signup-email'), 'sanne@example.com');
        await _agree(tester);
        expect(tester.takeException(), isNull);
        await _tap(tester, find.byKey(const Key('signup-next')));

        expect(find.text('Wanneer trainen jullie?'), findsOneWidget);
        await _tap(tester, find.byKey(const ValueKey('signup-day-4')));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(
          find.byKey(const Key('signup-trainings-continue')),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .getRect(find.byKey(const Key('signup-trainings-continue')))
              .bottom,
          lessThanOrEqualTo(568),
        );
        expect(tester.takeException(), isNull);

        await _tap(tester, find.byKey(const Key('signup-trainings-continue')));
        await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _tap(tester, find.byKey(const Key('login-code-help')));
        await tester.ensureVisible(find.byKey(const Key('login-code-resend')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
