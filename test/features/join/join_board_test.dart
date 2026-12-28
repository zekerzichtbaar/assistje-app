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
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';
import 'join_fixtures.dart';

final _show = 'GET ${JoinFixtures.joinPath}';
final _join = 'POST ${JoinFixtures.joinPath}';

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

/// Start de app op een iPhone van het bord (390×844) of een SE (375×667).
/// Uitgelogd gaat hij daarna naar [location]; ingelogd ([token]) wacht hij
/// alleen op [until] (de voorwaarden of het geen-teamscherm).
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  required Finder until,
  String? location,
  String? token,
  List<Map<String, dynamic>>? teams,
  Map<String, dynamic>? terms,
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
  final backend = TestBackend(token: token);
  await backend.init();
  backend.http
    ..on('GET /me', 200, ApiFixtures.meResponse(teams: teams, terms: terms))
    ..on('GET /teams/3/agenda', 200, ApiFixtures.emptyAgendaResponse());
  setup?.call(backend.http);
  final container = backend.container();
  addTearDown(container.dispose);
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  if (location != null) {
    await pumpUntilFound(tester, find.byKey(const Key('login-email')));
    container.read(routerProvider).go(location);
  }
  await pumpUntilFound(tester, until);
  await tester.pumpAndSettle();
  return (container, backend.http);
}

/// Naar de teamlink, uitgelogd, tot het eerste scherm (namenlijst) er staat.
Future<(ProviderContainer, FakeHttpAdapter)> _openJoin(
  WidgetTester tester, {
  bool dark = false,
  Size size = const Size(390, 844),
  double top = 47,
  double bottom = 34,
  double textScale = 1,
  Finder? until,
  void Function(FakeHttpAdapter http)? setup,
}) => _open(
  tester,
  location: AppRoutes.joinLink(JoinFixtures.token),
  until: until ?? find.byKey(const Key('join-role-spectator')),
  dark: dark,
  size: size,
  top: top,
  bottom: bottom,
  textScale: textScale,
  setup: (http) {
    http
      ..on(_show, 200, JoinFixtures.link())
      ..on(_join, 202, JoinFixtures.confirmationSent());
    setup?.call(http);
  },
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Van het eerste scherm naar het e-mailveld, als toeschouwer "Oma".
Future<void> _toEmail(WidgetTester tester) async {
  await _tap(tester, find.byKey(const Key('join-role-spectator')));
  await tester.enterText(find.byKey(const Key('join-name')), 'Oma');
  await tester.pump();
  await _tap(tester, find.byKey(const Key('join-next')));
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

const _cardShadow = [
  BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, 3)),
];
const _buttonShadow = [
  BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, 2)),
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
  expect(
    find.ancestor(of: card, matching: find.byType(Scrollable)),
    findsOneWidget,
  );

  // Kaart: wit, inkrand 1,5, ronding 24, kaartschaduw, 18 van de zijkanten.
  final cardDeco = _decoration(tester, card);
  expect(cardDeco.color, Colors.white);
  _expectInkBorder(cardDeco);
  expect(cardDeco.borderRadius, BorderRadius.circular(24));
  expect(cardDeco.boxShadow, _cardShadow);
  final cardRect = tester.getRect(card);
  expect(cardRect.left, 18);
  expect(cardRect.right, width - 18);
  expect(Theme.of(tester.element(card)).brightness, Brightness.light);
}

/// De hoofdknop: inkt met veldgroene letters en knopschaduw, 54 hoog.
void _expectInkButton(WidgetTester tester, Finder button) {
  final face = find.descendant(
    of: button,
    matching: find.byKey(const Key('door-button-face')),
  );
  final deco = _animated(tester, face);
  expect(deco.color, AssistjeDesign.sun);
  expect(deco.borderRadius, BorderRadius.circular(27));
  expect(deco.boxShadow, _buttonShadow);
  expect(tester.getSize(face).height, greaterThanOrEqualTo(54));
}

/// Een link: tikvlak van minstens 44, gecentreerd in de kaart.
void _expectLink(WidgetTester tester, Finder link) {
  final rect = tester.getRect(
    find.descendant(of: link, matching: find.byType(GestureDetector)),
  );
  expect(rect.height, greaterThanOrEqualTo(44));
  final card = tester.getRect(find.byKey(const Key('door-card')));
  expect(rect.center.dx, closeTo(card.center.dx, 0.5));
}

/// Een tikbaar vlak: wit, inkrand, ronding 14, knopschaduw, minstens 52.
void _expectTappablePanel(WidgetTester tester, Finder panel) {
  final face = find.descendant(
    of: panel,
    matching: find.byKey(const Key('join-panel-face')),
  );
  final deco = _animated(tester, face);
  expect(deco.color, Colors.white);
  _expectInkBorder(deco);
  expect(deco.borderRadius, BorderRadius.circular(14));
  expect(deco.boxShadow, _buttonShadow);
  expect(tester.getSize(face).height, greaterThanOrEqualTo(52));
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

/// Na de eerste stap: linksboven de pijl terug (witte stickerknop, 44, met
/// "Terug" voor VoiceOver), geen kruis en geen losse "Terug"-link.
void _expectBackArrow(WidgetTester tester) {
  final back = find.byKey(const Key('join-back'));
  expect(back, findsOneWidget);
  expect(tester.getSize(back), const Size(44, 44));
  expect(
    find.descendant(
      of: find.byType(StickerIconButton),
      matching: find.byIcon(PhosphorIconsBold.caretLeft),
    ),
    findsOneWidget,
  );
  expect(find.byKey(const Key('join-close')), findsNothing);
  expect(find.text('Terug'), findsNothing);
  expect(find.bySemanticsLabel('Terug'), findsOneWidget);
}

/// Het eerste scherm volgens de deur: de vraag als kop, Daan heet je
/// welkom, de namen als tikbare stickers en de twee uitwegen als links.
void _expectPickStep(WidgetTester tester) {
  _expectDoor(tester);

  // Daan klein (104) op de middenstip, zonder merknaam.
  final daan = find.byKey(const Key('door-logo'));
  expect(tester.getSize(daan), const Size(104, 104));
  expect(tester.getCenter(daan).dy, closeTo(DoorFieldPainter.centerY, 0.5));
  expect(find.byKey(const Key('door-brand')), findsNothing);

  // Sluitknop: de witte stickerknop met schaduw, tikvlak 44.
  final close = find.byKey(const Key('join-close'));
  expect(tester.getSize(close), const Size(44, 44));
  final closeFace = _animated(
    tester,
    find.descendant(
      of: find.byType(StickerIconButton),
      matching: find.byType(AnimatedContainer),
    ),
  );
  expect(closeFace.color, Colors.white);
  _expectInkBorder(closeFace);
  expect(closeFace.boxShadow, _buttonShadow);

  // De kop is alleen de vraag, in Archivo Black 24.
  final heading = tester.widget<Text>(find.text('Tik je naam aan'));
  expect(heading.style!.fontFamily, 'ArchivoBlack');
  expect(heading.style!.fontSize, 24);

  // Daan heet je persoonlijk welkom, in zijn wolkje.
  _expectDaanNote(tester, 'Hoi, ik ben Daan. Welkom bij Vogels 3!');

  _expectTappablePanel(tester, find.byKey(const ValueKey('join-player-12')));
  for (final key in ['join-not-listed', 'join-role-spectator']) {
    _expectLink(tester, find.byKey(Key(key)));
  }
}

void main() {
  setUpAll(_loadFonts);

  group('deur Meedoen', () {
    testWidgets('naam aantikken op de deur van het bord', (tester) async {
      await _openJoin(tester);
      _expectPickStep(tester);
    });

    testWidgets('in het donkere thema precies hetzelfde', (tester) async {
      await _openJoin(tester, dark: true);
      _expectPickStep(tester);
    });

    testWidgets('zonder selectie: meedoen is de hoofdknop, meekijken een '
        'link', (tester) async {
      await _open(
        tester,
        location: AppRoutes.joinLink(JoinFixtures.token),
        until: find.byKey(const Key('join-role-player')),
        setup: (http) =>
            http.on(_show, 200, JoinFixtures.link(players: const [])),
      );
      _expectDoor(tester);
      expect(find.text('Wat doe jij bij dit team?'), findsOneWidget);
      _expectDaanNote(tester, 'Hoi, ik ben Daan. Welkom bij Vogels 3!');
      _expectInkButton(tester, find.byKey(const Key('join-role-player')));
      final playerText = tester.widget<Text>(find.text('Ik speel mee'));
      expect(playerText.style!.color, AssistjeDesign.ink);
      _expectLink(tester, find.byKey(const Key('join-role-spectator')));
    });

    testWidgets('spelerrij: tikbare sticker die in zijn schaduw schuift', (
      tester,
    ) async {
      await _openJoin(tester);
      _expectDoor(tester);

      final row = find.byKey(const ValueKey('join-player-12'));
      _expectTappablePanel(tester, row);
      _expectTappablePanel(
        tester,
        find.byKey(const ValueKey('join-player-14')),
      );
      // Rugnummer in cond, de naam in Figtree 600 16.
      final number = tester.widget<Text>(
        find.descendant(of: row, matching: find.text('7')),
      );
      expect(number.style!.fontFamily, 'ArchivoNarrow');
      final name = find.descendant(
        of: row,
        matching: find.text('Jeroen Bakker'),
      );
      final nameStyle = DefaultTextStyle.of(tester.element(name)).style;
      expect(nameStyle.fontSize, 16);
      expect(nameStyle.fontWeight, FontWeight.w600);
      // Zonder rugnummer staat de naam even ver in als met.
      expect(
        tester.getRect(find.text('Linda de Lange')).left,
        tester.getRect(name).left,
      );

      for (final key in ['join-not-listed', 'join-role-spectator']) {
        _expectLink(tester, find.byKey(Key(key)));
      }

      // Ingedrukt: geen schaduw en 3/3 verschoven.
      final face = find.descendant(
        of: row,
        matching: find.byKey(const Key('join-panel-face')),
      );
      final gesture = await tester.startGesture(tester.getCenter(face));
      await tester.pumpAndSettle();
      final pressed = tester.widget<AnimatedContainer>(face);
      expect((pressed.decoration! as BoxDecoration).boxShadow, isNull);
      expect(pressed.transform, Matrix4.translationValues(0, 2, 0));
      await gesture.up();
      await tester.pumpAndSettle();

      // Losgelaten: door naar "… klopt dat?", Daan zegt wat dat betekent.
      expect(find.text('Jeroen Bakker, klopt dat?'), findsOneWidget);
      _expectDaanNote(
        tester,
        'Voor jezelf of voor je kind: je krijgt deze plek in het team, '
        'met rugnummer 7.',
      );
      _expectInkButton(tester, find.byKey(const Key('join-claim-yes')));
      _expectLink(tester, find.byKey(const Key('join-claim-no')));
    });

    testWidgets('na de eerste stap linksboven een pijl terug (zoals '
        'aanmelden), geen losse Terug-link; elke stap gaat één stap terug', (
      tester,
    ) async {
      await _openJoin(tester);
      // Eerste stap: het kruis.
      expect(find.byKey(const Key('join-close')), findsOneWidget);
      expect(find.byKey(const Key('join-back')), findsNothing);

      // "… klopt dat?" → pijl terug → de namenlijst.
      await _tap(tester, find.byKey(const Key('join-player-12')));
      _expectBackArrow(tester);
      await _tap(tester, find.byKey(const Key('join-back')));
      expect(find.byKey(const Key('join-player-12')), findsOneWidget);
      expect(find.byKey(const Key('join-close')), findsOneWidget);

      // Naam → e-mail; terug brengt je stap voor stap naar de lijst, met de
      // naam er nog in.
      await _tap(tester, find.byKey(const Key('join-role-spectator')));
      _expectBackArrow(tester);
      await tester.enterText(find.byKey(const Key('join-name')), 'Oma');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('join-next')));
      expect(find.byKey(const Key('join-email')), findsOneWidget);
      _expectBackArrow(tester);

      await _tap(tester, find.byKey(const Key('join-back')));
      final name = tester.widget<TextField>(find.byKey(const Key('join-name')));
      expect(name.controller!.text, 'Oma');
      _expectBackArrow(tester);

      await _tap(tester, find.byKey(const Key('join-back')));
      expect(find.byKey(const Key('join-player-12')), findsOneWidget);
      expect(find.byKey(const Key('join-close')), findsOneWidget);
      expect(find.byKey(const Key('join-back')), findsNothing);
    });

    testWidgets('velden: label boven het veld, crème met inkrand', (
      tester,
    ) async {
      await _openJoin(tester);
      await _tap(tester, find.byKey(const Key('join-role-spectator')));

      final label = find.text('JE NAAM');
      final labelText = tester.widget<Text>(label);
      expect(labelText.style!.fontFamily, 'ArchivoNarrow');
      expect(labelText.style!.fontSize, 13);
      final field = find.byKey(const Key('join-name'));
      expect(tester.getRect(field).top - tester.getRect(label).bottom, 6);
      final decoration = tester.widget<TextField>(field).decoration!;
      expect(decoration.labelText, isNull);
      expect(decoration.fillColor, const Color(0xFFFFFEFA));
      final border = decoration.enabledBorder! as OutlineInputBorder;
      expect(border.borderSide.color, AssistjeDesign.ink);
      expect(border.borderSide.width, AssistjeDesign.stickerBorder);
      expect(border.borderRadius, BorderRadius.circular(14));
      expect(tester.getSize(field).height, greaterThanOrEqualTo(52));

      await tester.enterText(field, 'Oma');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('join-next')));

      expect(find.text('E-MAILADRES'), findsOneWidget);
      final email = tester.widget<TextField>(
        find.byKey(const Key('join-email')),
      );
      expect(email.decoration!.labelText, isNull);
      expect(email.decoration!.hintText, 'naam@voorbeeld.nl');
      _expectInkButton(tester, find.byKey(const Key('join-submit')));
      _expectLink(tester, find.byKey(const Key('join-skip')));
      _expectBackArrow(tester);
      _expectDaanNote(
        tester,
        'Top, Oma! Met je e-mailadres kom je ook op een ander toestel '
        'binnen. Een wachtwoord heb je niet nodig.',
      );
      expect(
        find.text('Overslaan mag, maar zonder adres werkt alleen dit toestel.'),
        findsOneWidget,
      );
    });

    testWidgets('fouten: Daan zegt het tussen veld en knop, nooit rood', (
      tester,
    ) async {
      await _openJoin(
        tester,
        setup: (http) => http.on(_join, 403, JoinFixtures.demoRefusal()),
      );
      await _toEmail(tester);

      await tester.enterText(find.byKey(const Key('join-email')), 'oma@');
      await _tap(tester, find.byKey(const Key('join-submit')));
      const invalid = 'Vul een geldig e-mailadres in.';
      _expectDaanNote(tester, invalid, error: true);
      final errorRect = tester.getRect(find.text(invalid));
      expect(
        errorRect.top,
        greaterThan(tester.getRect(find.byKey(const Key('join-email'))).bottom),
      );
      expect(
        errorRect.bottom,
        lessThan(
          tester
              .getRect(
                find.descendant(
                  of: find.byKey(const Key('join-submit')),
                  matching: find.byKey(const Key('door-button-face')),
                ),
              )
              .top,
        ),
      );
      // Geen rode rand meer onder of om het veld.
      final field = tester.widget<TextField>(
        find.byKey(const Key('join-email')),
      );
      expect(field.decoration!.errorText, isNull);

      await tester.enterText(
        find.byKey(const Key('join-email')),
        'oma@example.com',
      );
      await _tap(tester, find.byKey(const Key('join-submit')));
      _expectDaanNote(
        tester,
        'Dit is een demo. Aanmelden kan hier niet.',
        error: true,
      );
      expect(find.text(invalid), findsNothing);
    });

    testWidgets('verstuurd: het codescherm, het adres als vlak zonder '
        'schaduw, Daan in zijn wolkje', (tester) async {
      await _openJoin(tester);
      await _toEmail(tester);
      await tester.enterText(
        find.byKey(const Key('join-email')),
        'jeroen@example.com',
      );
      await _tap(tester, find.byKey(const Key('join-submit')));

      expect(find.text('Wat is de code uit je mail?'), findsOneWidget);
      // Only text: with a border it looked like a field to fill in.
      expect(
        find.descendant(
          of: find.byKey(const Key('join-sent-email')),
          matching: find.byKey(const Key('join-panel-face')),
        ),
        findsNothing,
      );
      expect(find.byKey(const Key('join-code-login')), findsNothing);
      expect(find.byKey(const Key('login-code')), findsOneWidget);
      _expectDaanNote(
        tester,
        'Met dit adres heb je al een account, dus je hoeft niets aan te '
        'maken. Ik heb je een code van zes cijfers gemaild. Vul hem '
        'hieronder in, dan sta je in Vogels 3. Niets ontvangen? Kijk in je '
        'spam.',
      );
    });

    testWidgets('ongeldige link: Daan zegt het, de knop gaat naar de app', (
      tester,
    ) async {
      await _open(
        tester,
        location: AppRoutes.joinLink(JoinFixtures.token),
        until: find.byKey(const ValueKey('join-invalid')),
        setup: (http) => http.on(_show, 410, JoinFixtures.expired()),
      );
      _expectDoor(tester);
      expect(find.text('Deze teamlink werkt niet'), findsOneWidget);
      _expectDaanNote(tester, JoinFixtures.expiredMessage);
      _expectInkButton(
        tester,
        find.ancestor(
          of: find.text('Naar inloggen'),
          matching: find.byType(DoorBoardButton),
        ),
      );
    });

    testWidgets('bevestiglink en uitnodiging op dezelfde deur, ook donker', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        location: AppRoutes.joinConfirmLink(
          JoinFixtures.token,
          JoinFixtures.login,
          query: {'role': 'player', 'player': '12'},
        ),
        until: find.byKey(const Key('join-confirm-submit')),
        dark: true,
        setup: (http) => http
          ..on(
            'GET ${JoinFixtures.confirmPath}',
            200,
            JoinFixtures.confirmation(),
          )
          ..on(
            'GET ${JoinFixtures.invitePath}',
            200,
            JoinFixtures.inviteInfo(),
          ),
      );
      _expectDoor(tester);
      expect(find.byKey(const Key('join-close')), findsOneWidget);
      _expectInkButton(tester, find.byKey(const Key('join-confirm-submit')));
      _expectDaanNote(
        tester,
        'Was jij dit niet? Sluit dit scherm, dan gebeurt er niets.',
      );

      container
          .read(routerProvider)
          .go(AppRoutes.inviteLink(JoinFixtures.invite));
      await pumpUntilFound(tester, find.byKey(const Key('invite-accept')));
      await tester.pumpAndSettle();
      _expectDoor(tester);
      expect(find.text('Hallo Sam de Vries'), findsOneWidget);
      _expectInkButton(tester, find.byKey(const Key('invite-accept')));
    });

    testWidgets('HIG: tikvlakken, labels en contrast', (tester) async {
      await _openJoin(tester);
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _tap(tester, find.byKey(const Key('join-role-spectator')));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _tap(tester, find.byKey(const Key('join-back')));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      // VoiceOver leest de spelerrij als één knop met nummer en naam.
      final node = tester.getSemantics(
        find.byKey(const ValueKey('join-player-12')),
      );
      expect(node.label, contains('Jeroen Bakker'));
      expect(node, isSemantics(isButton: true));
      handle.dispose();
    }, tags: 'a11y');

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        await _openJoin(
          tester,
          size: const Size(375, 667),
          top: 20,
          bottom: 0,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        _expectDoor(tester, width: 375);

        await tester.ensureVisible(
          find.byKey(const Key('join-role-spectator')),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byKey(const Key('join-role-spectator'))).bottom,
          lessThanOrEqualTo(667),
        );

        await _toEmail(tester);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const Key('join-skip')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('SE met grote tekst ($scale×): "met dit account" en "ben jij '
          '…?" na de code', (tester) async {
        await _openJoin(
          tester,
          size: const Size(375, 667),
          top: 20,
          bottom: 0,
          textScale: scale,
          setup: (http) => http
            ..on(
              _show,
              200,
              JoinFixtures.link(accountName: 'Sam van den Broek-Hendriksen'),
            )
            ..on(
              '$_join/code',
              200,
              JoinFixtures.tokenResponse(
                name: 'Bas van den Broek-Hendriksen',
                alreadyMember: true,
              ),
            ),
          until: find.byKey(const Key('join-account-no')),
        );
        final handle = tester.ensureSemantics();
        Future<void> check(String key) async {
          await tester.ensureVisible(find.byKey(Key(key)));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.getRect(find.byKey(Key(key))).bottom,
            lessThanOrEqualTo(667),
          );
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        await check('join-account-no');
        await _tap(tester, find.byKey(const Key('join-account-no')));
        await _toEmail(tester);
        await tester.enterText(
          find.byKey(const Key('join-email')),
          'jeroen@example.com',
        );
        await _tap(tester, find.byKey(const Key('join-submit')));
        await tester.enterText(find.byKey(const Key('login-code')), '042917');
        await pumpUntilFound(tester, find.byKey(const Key('join-member-no')));
        await check('join-member-no');
        handle.dispose();
      });
    }
  });

  group('deur Voorwaarden', () {
    for (final dark in [false, true]) {
      testWidgets('de deur van het bord${dark ? ' (donker)' : ''}', (
        tester,
      ) async {
        await _open(
          tester,
          token: '12|abc',
          terms: ApiFixtures.terms(),
          dark: dark,
          until: find.byKey(const Key('terms-gate')),
        );
        _expectDoor(tester);
        // De volle held: het logo van 136 op de middenstip, zonder merknaam
        // en tagline.
        expect(
          tester.getSize(find.byKey(const Key('door-logo'))),
          const Size(136, 136),
        );
        expect(find.byKey(const Key('door-brand')), findsNothing);
        expect(find.byKey(const Key('door-tagline')), findsNothing);

        final heading = tester.widget<Text>(
          find.text('Voorwaarden en privacy'),
        );
        expect(heading.style!.fontFamily, 'ArchivoBlack');
        for (final key in ['terms-open-terms', 'terms-open-privacy']) {
          _expectLink(tester, find.byKey(Key(key)));
        }
        _expectInkButton(tester, find.byKey(const Key('terms-accept')));
        // Links boven de knop.
        expect(
          tester.getRect(find.byKey(const Key('terms-open-privacy'))).bottom,
          lessThanOrEqualTo(
            tester.getRect(find.byKey(const Key('terms-accept'))).top,
          ),
        );
      });
    }

    testWidgets('mislukt: Daan zegt het, zonder rood vlak', (tester) async {
      final (_, http) = await _open(
        tester,
        token: '12|abc',
        terms: ApiFixtures.terms(),
        until: find.byKey(const Key('terms-gate')),
      );
      http.on('POST /profile/terms', 500, {'message': 'Server Error'});
      await _tap(tester, find.byKey(const Key('terms-accept')));
      _expectDaanNote(
        tester,
        'Dat lukte niet. Probeer het opnieuw.',
        error: true,
      );
      expect(find.byKey(const Key('terms-gate')), findsOneWidget);
    });

    testWidgets('SE bij AX5: niets loopt over, de knop is bereikbaar', (
      tester,
    ) async {
      await _open(
        tester,
        token: '12|abc',
        terms: ApiFixtures.terms(),
        size: const Size(375, 667),
        top: 20,
        bottom: 0,
        textScale: 3.12,
        until: find.byKey(const Key('terms-gate')),
      );
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const Key('terms-accept')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byKey(const Key('terms-accept'))).bottom,
        lessThanOrEqualTo(667),
      );
    });
  });

  group('deur Geen team', () {
    for (final dark in [false, true]) {
      testWidgets('de deur van het bord${dark ? ' (donker)' : ''}', (
        tester,
      ) async {
        await _open(
          tester,
          token: '12|abc',
          teams: const [],
          dark: dark,
          until: find.byKey(const Key('no-team-signup')),
        );
        _expectDoor(tester);
        expect(find.byKey(const Key('door-logo')), findsOneWidget);
        final heading = tester.widget<Text>(find.text('Nog geen team'));
        expect(heading.style!.fontFamily, 'ArchivoBlack');
        expect(
          find.text(
            'Je bent nog geen lid van een team. Vraag je trainer om de '
            'teamlink.',
          ),
          findsOneWidget,
        );
        _expectInkButton(tester, find.byKey(const Key('no-team-check')));
        _expectLink(tester, find.byKey(const Key('no-team-signup')));
        _expectLink(tester, find.byKey(const Key('no-team-logout')));
      });
    }

    testWidgets('HIG en SE bij AX5', (tester) async {
      await _open(
        tester,
        token: '12|abc',
        teams: const [],
        until: find.byKey(const Key('no-team-signup')),
      );
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();

      tester.view
        ..physicalSize = const Size(375, 667) * 3
        ..padding = const FakeViewPadding(top: 60)
        ..viewPadding = const FakeViewPadding(top: 60);
      tester.platformDispatcher.textScaleFactorTestValue = 3.12;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const Key('no-team-signup')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }, tags: 'a11y');
  });
}
