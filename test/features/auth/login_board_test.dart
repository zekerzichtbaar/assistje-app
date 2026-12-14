import 'dart:convert';
import 'dart:math' as math;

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
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';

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

/// Een iPhone van het bord (390×844) of een SE (375×667).
Future<(ProviderContainer, TestBackend)> _launch(
  WidgetTester tester, {
  bool dark = false,
  Size size = const Size(390, 844),
  double top = 47,
  double bottom = 34,
  double textScale = 1,
  String? token,
  void Function(TestBackend backend)? setup,
  Finder? until,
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
  setup?.call(backend);
  final container = backend.container();
  addTearDown(container.dispose);
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(tester, until ?? find.byKey(const Key('login-email')));
  return (container, backend);
}

BoxDecoration _decoration(WidgetTester tester, Finder finder) =>
    tester.widget<Container>(finder).decoration! as BoxDecoration;

/// De dichtstbijzijnde [Transform] boven [finder].
Finder _turn(Finder finder) =>
    find.ancestor(of: finder, matching: find.byType(Transform)).first;

/// De draaiing van de dichtstbijzijnde [Transform] boven [finder], in graden.
double _degrees(WidgetTester tester, Finder finder) {
  final transform = tester.widget<Transform>(_turn(finder)).transform;
  return math.atan2(transform.storage[1], transform.storage[0]) * 180 / math.pi;
}

void _expectInkBorder(BoxDecoration decoration) {
  final border = decoration.border! as Border;
  expect(border.top.color, AssistjeDesign.ink);
  expect(border.top.width, AssistjeDesign.stickerBorder);
}

/// Alles van het bord Inloggen, stap 1.
void _expectBoard(WidgetTester tester) {
  // Grond: veldgroen met banen van 48, middenlijn, middencirkel en -stip.
  final ground = find.byKey(const Key('door-ground'));
  expect(ground, findsOneWidget);
  expect(
    tester.renderObject(ground),
    paints
      ..rect(color: AssistjeDesign.grass)
      ..rect(
        rect: const Rect.fromLTWH(48, 0, 48, 844),
        color: const Color(0xFF55EB9C),
      )
      ..line(color: const Color(0xB3FFFFFF), strokeWidth: 4)
      ..circle(x: 195, y: 250, radius: 118, color: const Color(0xB3FFFFFF))
      ..circle(x: 195, y: 250, radius: 6, color: const Color(0xB3FFFFFF)),
  );
  // Vast: de grond scrolt niet mee, de kaart wel.
  expect(
    find.ancestor(of: ground, matching: find.byType(Scrollable)),
    findsNothing,
  );
  expect(
    find.ancestor(
      of: find.byKey(const Key('door-card')),
      matching: find.byType(Scrollable),
    ),
    findsOneWidget,
  );

  // Het logo in een wit rondje van 136, inkrand, kaartschaduw, −4°.
  final logo = find.byKey(const Key('door-logo'));
  expect(tester.getSize(logo), const Size(136, 136));
  final logoDeco = _decoration(tester, logo);
  expect(logoDeco.color, Colors.white);
  expect(logoDeco.shape, BoxShape.circle);
  _expectInkBorder(logoDeco);
  expect(logoDeco.boxShadow, [
    const BoxShadow(color: AssistjeDesign.ink, offset: Offset(4, 4)),
  ]);
  expect(_degrees(tester, logo), closeTo(-4, 0.01));
  final image = tester.widget<SvgPicture>(
    find.descendant(of: logo, matching: find.byType(SvgPicture)),
  );
  expect(
    (image.bytesLoader as SvgAssetLoader).assetName,
    Presenter.assistje.asset,
  );
  expect((image.width, image.height), (66.0, 84.0));
  // Bovenkant zoals op het bord: 96 van de bovenkant van het scherm (vóór
  // het draaien).
  expect(tester.getRect(_turn(logo)).top, 96);

  // "Assistje" in de gewone letter van de app, zonder witte rand.
  final brand = tester.widget<Text>(find.byKey(const Key('door-brand')));
  expect(brand.data, 'Assistje');
  expect(brand.style!.fontFamily, isNull);
  expect(brand.style!.fontSize, 46);
  expect(brand.style!.height, 1);
  expect(brand.style!.shadows, isNull);

  // Tagline als zon-gele pil, +2°, cond 14.
  final tagline = find.byKey(const Key('door-tagline'));
  final taglineDeco = _decoration(tester, tagline);
  expect(taglineDeco.color, AssistjeDesign.sun);
  _expectInkBorder(taglineDeco);
  expect(_degrees(tester, tagline), closeTo(2, 0.01));
  final taglineText = tester.widget<Text>(
    find.text('DE TEAMAPP VOOR AMATEURTEAMS'),
  );
  expect(taglineText.style!.fontFamily, 'ArchivoNarrow');
  expect(taglineText.style!.fontSize, 14);

  // Kaart: wit, inkrand, ronding 24, kaartschaduw; 18 van de zijkanten en
  // 44 van onder.
  final card = find.byKey(const Key('door-card'));
  final cardDeco = _decoration(tester, card);
  expect(cardDeco.color, Colors.white);
  _expectInkBorder(cardDeco);
  expect(cardDeco.borderRadius, BorderRadius.circular(24));
  expect(cardDeco.boxShadow, [
    const BoxShadow(color: AssistjeDesign.ink, offset: Offset(4, 4)),
  ]);
  final cardRect = tester.getRect(card);
  expect(cardRect.left, 18);
  expect(cardRect.right, 390 - 18);
  expect(cardRect.bottom, 844 - 44);
  // Binnen de kaart is het thema licht, ook als de app donker is.
  expect(Theme.of(tester.element(card)).brightness, Brightness.light);

  // Kop Archivo Black 24.
  final headline = tester.widget<Text>(find.text('Log in bij je team'));
  expect(headline.style!.fontFamily, 'ArchivoBlack');
  expect(headline.style!.fontSize, 24);

  // Daan loodst je erdoorheen, als avatar met een ballon in de kaart.
  expect(
    find.descendant(
      of: find.byKey(const Key('login-intro')),
      matching: find.byType(PresenterFace),
    ),
    findsOneWidget,
  );

  // Label cond 13 boven het veld (6 ertussen), geen zwevend label in het veld.
  final label = find.text('E-MAILADRES');
  final labelText = tester.widget<Text>(label);
  expect(labelText.style!.fontFamily, 'ArchivoNarrow');
  expect(labelText.style!.fontSize, 13);
  final field = find.byKey(const Key('login-email'));
  expect(tester.getRect(field).top - tester.getRect(label).bottom, 6);

  // Veld: crème, inkrand 1,5, ronding 14, 52 hoog.
  final decoration = tester.widget<TextField>(field).decoration!;
  expect(decoration.labelText, isNull);
  expect(decoration.hintText, 'naam@voorbeeld.nl');
  expect(decoration.fillColor, const Color(0xFFFFFDF4));
  final border = decoration.enabledBorder! as OutlineInputBorder;
  expect(border.borderSide.color, AssistjeDesign.ink);
  expect(border.borderSide.width, AssistjeDesign.stickerBorder);
  expect(border.borderRadius, BorderRadius.circular(14));
  expect(tester.getSize(field).height, 52);

  // Knop: inkt met veldgroene tekst en een pijl, knopschaduw, 54 hoog.
  final face = find.byKey(const Key('door-button-face'));
  final faceDeco =
      tester.widget<AnimatedContainer>(face).decoration! as BoxDecoration;
  expect(faceDeco.color, AssistjeDesign.ink);
  expect(faceDeco.borderRadius, BorderRadius.circular(14));
  expect(faceDeco.boxShadow, [
    const BoxShadow(color: AssistjeDesign.ink, offset: Offset(3, 3)),
  ]);
  expect(tester.getSize(face).height, 54);
  final buttonText = tester.widget<Text>(find.text('Stuur mij een code'));
  expect(buttonText.style!.color, AssistjeDesign.grass);
  expect(buttonText.style!.fontWeight, FontWeight.w800);
  expect(buttonText.style!.fontSize, 17);
  expect(
    find.descendant(of: face, matching: find.byType(Icon)),
    findsOneWidget,
  );

  // Twee links onder elkaar, gecentreerd, tikvlak ≥ 44.
  final signup = find.byKey(const Key('login-signup'));
  final teamlink = find.byKey(const Key('login-teamlink'));
  for (final link in [signup, teamlink]) {
    final rect = tester.getRect(
      find.descendant(of: link, matching: find.byType(GestureDetector)),
    );
    expect(rect.height, greaterThanOrEqualTo(44));
    expect(rect.center.dx, closeTo(195, 0.5));
  }
  expect(
    tester.getRect(teamlink).top,
    greaterThanOrEqualTo(tester.getRect(signup).bottom),
  );
  expect(find.text('Nieuw team aanmelden'), findsOneWidget);
  expect(find.text('Ik heb een teamlink'), findsOneWidget);
}

void main() {
  setUpAll(_loadFonts);

  group('bord Inloggen', () {
    testWidgets('stap 1 volgens het bord', (tester) async {
      await _launch(tester);
      _expectBoard(tester);
    });

    testWidgets('in het donkere thema precies hetzelfde', (tester) async {
      await _launch(tester, dark: true);
      _expectBoard(tester);
    });

    testWidgets('de knop schuift ingedrukt in zijn schaduw', (tester) async {
      await _launch(tester);
      final face = find.byKey(const Key('door-button-face'));
      final gesture = await tester.startGesture(tester.getCenter(face));
      await tester.pumpAndSettle();
      final pressed = tester.widget<AnimatedContainer>(face);
      expect((pressed.decoration! as BoxDecoration).boxShadow, isEmpty);
      expect(pressed.transform, Matrix4.translationValues(3, 3, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      final released =
          tester.widget<AnimatedContainer>(face).decoration! as BoxDecoration;
      expect(released.boxShadow, isNotEmpty);
    });

    testWidgets('HIG: tikvlakken, labels en contrast', (tester) async {
      await _launch(tester);
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    }, tags: 'a11y');

    testWidgets('VoiceOver leest het label bij het veld', (tester) async {
      await _launch(tester);
      final handle = tester.ensureSemantics();
      final node = tester.getSemantics(find.byKey(const Key('login-email')));
      expect(node.label, startsWith('E-mailadres'));
      expect(node, isSemantics(isTextField: true));
      handle.dispose();
    });

    testWidgets('Daan praat: sessie verlopen en fouten in een ballon', (
      tester,
    ) async {
      await _launch(
        tester,
        token: '12|ingetrokken',
        setup: (backend) =>
            backend.http.on('GET /me', 401, {'message': 'Unauthenticated.'}),
      );
      final expired = find.byKey(const Key('login-session-expired'));
      expect(
        find.descendant(of: expired, matching: find.byType(PresenterFace)),
        findsOneWidget,
      );
      final expiredBubble = _decoration(
        tester,
        find.descendant(
          of: expired,
          matching: find.byKey(const Key('door-note-bubble')),
        ),
      );
      expect(expiredBubble.color, const Color(0xFFFFFDF4));
      expect(expiredBubble.boxShadow, isNull);
      _expectInkBorder(expiredBubble);

      await tester.enterText(find.byKey(const Key('login-email')), 'sam');
      await tester.tap(find.text('Stuur mij een code'));
      await tester.pump();
      final error = find.text('Vul een geldig e-mailadres in.');
      expect(
        tester.widget<Text>(error).style!.color,
        AssistjeDesign.dangerText,
      );
      // Geen rood vlak: de ballon is crème met een inkrand.
      final errorBubble = _decoration(
        tester,
        find.ancestor(
          of: error,
          matching: find.byKey(const Key('door-note-bubble')),
        ),
      );
      expect(errorBubble.color, const Color(0xFFFFFDF4));
      _expectInkBorder(errorBubble);
      // Tussen het veld en de knop.
      final errorRect = tester.getRect(error);
      expect(
        errorRect.top,
        greaterThan(
          tester.getRect(find.byKey(const Key('login-email'))).bottom,
        ),
      );
      expect(
        errorRect.bottom,
        lessThan(tester.getRect(find.byKey(const Key('door-button-face'))).top),
      );
    });

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        await _launch(
          tester,
          size: const Size(375, 667),
          top: 20,
          bottom: 0,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        // De kaart scrolt; de knop en de links zijn bereikbaar.
        await tester.ensureVisible(find.byKey(const Key('login-teamlink')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final link = tester.getRect(find.byKey(const Key('login-teamlink')));
        expect(link.bottom, lessThanOrEqualTo(667));
      });
    }

    testWidgets('de links werken: aanmelden en teamlink plakken', (
      tester,
    ) async {
      final (container, _) = await _launch(tester);
      String? clipboard;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData' && clipboard != null
            ? <String, Object?>{'text': clipboard}
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      // Niets op het klembord: Daan zegt het.
      await tester.tap(find.text('Ik heb een teamlink'));
      await tester.pumpAndSettle();
      expect(
        find.ancestor(
          of: find.text(
            'Geen teamlink gevonden. Kopieer de link uit de groepsapp en tik '
            'dan nog een keer.',
          ),
          matching: find.byKey(const Key('door-note-bubble')),
        ),
        findsOneWidget,
      );

      // Een teamlink op het klembord: door naar meedoen.
      final token = 'Ab3_' * 3;
      clipboard = 'Doe mee: https://vogels.assistje.nl/meedoen/$token';
      await tester.tap(find.text('Ik heb een teamlink'));
      await tester.pump();
      expect(
        container.read(routerProvider).state.uri.path,
        AppRoutes.joinLink(token),
      );
      // Het meedoen-scherm laadt de link (hier een 404).
      await tester.pumpAndSettle();
    });

    testWidgets('met het toetsenbord blijven veld en knop in beeld', (
      tester,
    ) async {
      await _launch(
        tester,
        size: const Size(375, 667),
        top: 20,
        bottom: 0,
        textScale: 2,
      );
      await tester.showKeyboard(find.byKey(const Key('login-email')));
      tester.view.viewInsets = const FakeViewPadding(bottom: 260 * 3);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      const visible = Rect.fromLTRB(0, 20, 375, 667 - 260);
      for (final key in ['login-email', 'door-button-face']) {
        final rect = tester.getRect(find.byKey(Key(key)));
        expect(visible.contains(rect.topLeft), isTrue, reason: key);
        expect(visible.contains(rect.bottomRight), isTrue, reason: key);
      }
      // De held maakt plaats.
      expect(find.byKey(const Key('door-logo')), findsNothing);

      // Toetsenbord dicht: de held komt terug.
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('door-logo')), findsOneWidget);
    });

    testWidgets('stap 2 in dezelfde vorm, terugknop als sticker', (
      tester,
    ) async {
      final (container, _) = await _launch(tester, dark: true);
      container
          .read(routerProvider)
          .go('${AppRoutes.loginCode}?email=sam%40example.com');
      await pumpUntilFound(tester, find.byKey(const Key('login-code')));

      expect(find.byKey(const Key('door-ground')), findsOneWidget);
      final cardDeco = _decoration(tester, find.byKey(const Key('door-card')));
      expect(cardDeco.color, Colors.white);
      _expectInkBorder(cardDeco);
      expect(cardDeco.borderRadius, BorderRadius.circular(24));

      // Een kleiner logo, op de middenstip.
      final logo = find.byKey(const Key('door-logo'));
      expect(tester.getSize(logo), const Size(104, 104));
      expect(tester.getCenter(logo).dy, DoorFieldPainter.centerY);
      expect(find.byKey(const Key('door-brand')), findsNothing);

      // Codeveld in de invoerstijl van stap 1, label erboven.
      final code = tester.widget<TextField>(
        find.byKey(const Key('login-code')),
      );
      expect(code.decoration!.fillColor, const Color(0xFFFFFDF4));
      expect(code.decoration!.labelText, isNull);
      expect(find.text('INLOGCODE'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('login-code'))).height,
        greaterThanOrEqualTo(52),
      );

      // Terugknop: de witte stickerknop (ook in donker), tikvlak 44.
      final back = find.byKey(const Key('login-code-back'));
      expect(tester.getSize(back), const Size(44, 44));
      final backFace =
          tester
                  .widget<AnimatedContainer>(
                    find.descendant(
                      of: find.byType(StickerIconButton),
                      matching: find.byType(AnimatedContainer),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(backFace.color, Colors.white);
      _expectInkBorder(backFace);
      expect(backFace.boxShadow, [
        const BoxShadow(color: AssistjeDesign.ink, offset: Offset(3, 3)),
      ]);

      // Dezelfde knop en links.
      final faceDeco =
          tester
                  .widget<AnimatedContainer>(
                    find.byKey(const Key('door-button-face')),
                  )
                  .decoration!
              as BoxDecoration;
      expect(faceDeco.color, AssistjeDesign.ink);
      for (final key in ['login-code-resend', 'login-code-other-email']) {
        final rect = tester.getRect(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(GestureDetector),
          ),
        );
        expect(rect.height, greaterThanOrEqualTo(44), reason: key);
      }

      // Terug naar stap 1.
      await tester.tap(back);
      await pumpUntilFound(tester, find.byKey(const Key('login-email')));
    });

    testWidgets('laadfout bij het opstarten in dezelfde kaart', (tester) async {
      final (_, backend) = await _launch(
        tester,
        token: '12|abc',
        setup: (backend) =>
            backend.http.on('GET /me', 500, {'message': 'Server Error'}),
        until: find.text('We konden je gegevens niet laden.'),
      );
      final card = find.byKey(const Key('door-card'));
      expect(
        find.descendant(
          of: card,
          matching: find.text('We konden je gegevens niet laden.'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('splash-error')),
          matching: find.byType(PresenterFace),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('door-logo')), findsOneWidget);

      await tester.tap(find.text('Opnieuw proberen'));
      await tester.pumpAndSettle();
      expect(backend.http.requestsTo('GET /me'), hasLength(2));
    });
  });
}
