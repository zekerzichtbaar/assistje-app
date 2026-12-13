import 'dart:convert';

import 'package:assistje/app.dart';
import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/push/device_repository.dart';
import 'package:assistje/core/push/local_notifier.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/daan_bubble.dart';
import 'package:assistje/core/widgets/presenter.dart';
import 'package:assistje/core/widgets/sticker_divider.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:assistje/features/auth/presentation/widgets/door_board.dart';
import 'package:assistje/features/onboarding/application/player_intro.dart';
import 'package:assistje/features/onboarding/presentation/widgets/intro_highlight.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/push/fake_push.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../../helpers/test_app.dart';
import '../player_management/pm_fixtures.dart';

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

Finder _key(String key) => find.byKey(ValueKey(key));

const _devices = 'POST /devices';

/// Push "geconfigureerd" met [push] als pushdienst.
List<Override> _pushOverrides(FakePushMessaging push) => [
  pushMessagingProvider.overrideWithValue(push),
  localNotifierProvider.overrideWithValue(FakeLocalNotifier()),
  deviceRepositoryProvider.overrideWith(
    (ref) => DeviceRepository(
      ref.watch(apiClientProvider),
      platform: TargetPlatform.iOS,
    ),
  ),
];

void _devicesRoute(FakeHttpAdapter http) => http.on(_devices, 201, {
  'data': {'id': 42, 'platform': 'ios', 'app_version': '1.0.0+1'},
});

/// Start ingelogd op een iPhone van het bord (390×844) of een SE, en wacht
/// tot de intro er staat: de trainer-intro (nieuw team, onboarding open) of,
/// met [player], de speler-intro (net lid geworden). Met [askPush] heeft dit
/// toestel nog niets besloten over meldingen: dan komt de meldingen-stap.
Future<ProviderContainer> _openIntro(
  WidgetTester tester, {
  bool player = false,
  bool askPush = false,
  bool dark = false,
  Size size = const Size(390, 844),
  double top = 47,
  double bottom = 34,
  double textScale = 1,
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
  final membership = player
      ? ApiFixtures.membership()
      : ApiFixtures.membership(role: 'trainer', onboardingOpen: true);
  final backend = TestBackend(
    token: '12|abc',
    prefs: {if (player) PlayerIntroStore.pendingKey(7, 3): true},
  );
  await backend.init();
  backend.http
    ..on('GET /me', 200, ApiFixtures.meResponse(teams: [membership]))
    ..on('GET /teams/3/agenda', 200, ApiFixtures.emptyAgendaResponse())
    ..on('GET /teams/3/teamlink', 200, PmFixtures.teamLink());
  _devicesRoute(backend.http);
  final push = FakePushMessaging(
    status: askPush
        ? PushPermissionStatus.undecided
        : PushPermissionStatus.granted,
  );
  final container = ProviderContainer(
    overrides: [...backend.overrides, ..._pushOverrides(push)],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  // Op de stap zelf wachten: bij grote tekst ligt de kaart nog buiten beeld
  // (en is hij nog niet gebouwd).
  await pumpUntilFound(
    tester,
    _key(player ? 'player-intro-step-rsvp' : 'intro-step-invite'),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _next(WidgetTester tester) => _tap(tester, _key('intro-next'));

BoxDecoration _decoration(WidgetTester tester, Finder finder) =>
    tester.widget<Container>(finder).decoration! as BoxDecoration;

BoxDecoration _animated(WidgetTester tester, Finder finder) =>
    tester.widget<AnimatedContainer>(finder).decoration! as BoxDecoration;

void _expectInkBorder(BoxDecoration decoration) {
  final border = decoration.border! as Border;
  expect(border.top.color, AssistjeDesign.ink);
  expect(border.top.width, AssistjeDesign.stickerBorder);
}

const _buttonShadow = [
  BoxShadow(color: AssistjeDesign.ink, offset: Offset(3, 3)),
];

/// De grond van de deur onder [screen], vast (niet in iets dat scrolt), en
/// het lichte thema in de stappen, ook als de app donker is.
void _expectDoorGround(WidgetTester tester, String screen) {
  final ground = find.descendant(
    of: _key(screen),
    matching: find.byKey(const Key('door-ground')),
  );
  expect(ground, findsOneWidget);
  expect(tester.widget<CustomPaint>(ground).painter, isA<DoorFieldPainter>());
  expect(
    find.ancestor(of: ground, matching: find.byType(Scrollable)),
    findsNothing,
  );
  final pages = _key('intro-pages');
  expect(
    Theme.of(tester.element(pages)).brightness,
    Brightness.light,
    reason: 'de intro is altijd licht',
  );
}

/// De hoofdknop: een `DoorBoardButton`, inkt met knopschaduw, ≥ 54 hoog,
/// 18 van de zijkanten.
void _expectMainButton(WidgetTester tester, String key, {double width = 390}) {
  final button = _key(key);
  expect(tester.widget(button), isA<DoorBoardButton>());
  final face = find.descendant(
    of: button,
    matching: find.byKey(const Key('door-button-face')),
  );
  final deco = _animated(tester, face);
  expect(deco.color, AssistjeDesign.ink);
  expect(deco.boxShadow, _buttonShadow);
  final rect = tester.getRect(face);
  expect(rect.height, greaterThanOrEqualTo(54));
  expect(rect.left, 18);
  expect(rect.right, width - 18);
}

/// "Later": een witte sticker met inkrand en knopschaduw, tikvlak ≥ 44.
void _expectLater(WidgetTester tester) {
  final later = _key('intro-later');
  expect(later, findsOneWidget);
  final size = tester.getSize(later);
  expect(size.height, greaterThanOrEqualTo(44));
  expect(size.width, greaterThanOrEqualTo(44));
  final deco = _animated(
    tester,
    find.descendant(
      of: later,
      matching: find.byKey(const Key('intro-later-face')),
    ),
  );
  expect(deco.color, Colors.white);
  _expectInkBorder(deco);
  expect(deco.boxShadow, _buttonShadow);
}

/// Een informerende kaart van de intro: wit, inkrand, ronding 24, geen
/// schaduw (regel 2).
void _expectInfoCard(WidgetTester tester, Finder card) {
  final deco = _decoration(
    tester,
    find.descendant(of: card, matching: find.byType(Container)).first,
  );
  expect(deco.color, Colors.white);
  _expectInkBorder(deco);
  expect(deco.borderRadius, BorderRadius.circular(24));
  expect(deco.boxShadow, anyOf(isNull, isEmpty));
}

/// Wat Daan bovenaan [step] zegt.
String _daanSays(WidgetTester tester, Finder step) => tester
    .widget<PresenterSays>(
      find.descendant(of: step, matching: find.byType(PresenterSays)),
    )
    .text;

void main() {
  setUpAll(_loadFonts);

  group('intro op de deur', () {
    for (final dark in [false, true]) {
      testWidgets('trainer: grond van de deur, vast; hoofdknop en "Later"'
          '${dark ? ' (donker: dezelfde lichte intro)' : ''}', (tester) async {
        await _openIntro(tester, dark: dark);

        _expectDoorGround(tester, 'intro-screen');
        _expectMainButton(tester, 'intro-next');
        _expectLater(tester);
        expect(tester.getRect(_key('intro-later')).right, 390 - 18);

        // Streepjes in inkt met inkrand: de huidige vol, de rest wit.
        expect(_key('intro-dots-0'), findsOneWidget);
        final current = _animated(tester, _key('intro-dot-0'));
        expect(current.color, AssistjeDesign.ink);
        _expectInkBorder(current);
        final upcoming = _animated(tester, _key('intro-dot-1'));
        expect(upcoming.color, Colors.white);
        _expectInkBorder(upcoming);
        expect(tester.getSemantics(_key('intro-dots-0')).label, 'Stap 1 van 3');

        // Daan praat bovenaan; de kaart eronder ligt op 18 van de zijkanten.
        final step = _key('intro-step-invite');
        expect(_daanSays(tester, step), startsWith('Hoi, ik ben Daan.'));
        final card = _key('intro-invite-card');
        _expectInfoCard(tester, card);
        expect(tester.getRect(card).left, 18);
        expect(tester.getRect(card).right, 390 - 18);
        expect(
          tester.getRect(find.byType(PresenterSays)).bottom,
          lessThan(tester.getRect(card).top),
        );
      });
    }

    testWidgets('puntenkaart: inkrand, geen schaduw, stippellijnen', (
      tester,
    ) async {
      await _openIntro(tester);
      await _next(tester);

      final step = _key('intro-step-fines');
      final card = find.descendant(of: step, matching: _key('intro-points'));
      _expectInfoCard(tester, card);
      // Kop van de deur (Archivo Black 24), dan drie punten met elk een
      // stippellijn erboven; geen grijze Divider meer.
      final heading = tester.widget<Text>(
        find.text('Boetes en taken regelen zichzelf'),
      );
      expect(heading.style!.fontFamily, 'ArchivoBlack');
      expect(heading.style!.fontSize, 24);
      expect(
        find.descendant(of: card, matching: find.byType(StickerDivider)),
        findsNWidgets(3),
      );
      expect(
        find.descendant(of: card, matching: find.byType(Divider)),
        findsNothing,
      );
      // Boetes en taken: perzik (regel 3), rondjes met inkrand.
      final discs = find.descendant(of: card, matching: find.byType(IntroDisc));
      expect(discs, findsNWidgets(3));
      for (final disc in tester.widgetList<IntroDisc>(discs)) {
        expect(disc.color, AssistjeDesign.peach);
      }
      expect(_daanSays(tester, step), startsWith('Wie moet er rijden'));

      await _next(tester);
      final lineup = find.descendant(
        of: _key('intro-step-lineup'),
        matching: find.byType(IntroDisc),
      );
      // Opstelling en live: de wedstrijd, dus veldgroen.
      for (final disc in tester.widgetList<IntroDisc>(lineup)) {
        expect(disc.color, AssistjeDesign.grass);
      }
      _expectMainButton(tester, 'intro-next');
      expect(find.text('Naar de app'), findsOneWidget);
    });

    testWidgets('uitnodigen: de knoppen hebben schaduw, de kaart niet', (
      tester,
    ) async {
      await _openIntro(tester);

      for (final key in [
        'intro-invite-share',
        'intro-invite-copy',
        'intro-invite-qr',
      ]) {
        final face = find.descendant(
          of: _key(key),
          matching: find.byType(AnimatedContainer),
        );
        final deco = _animated(tester, face);
        _expectInkBorder(deco);
        expect(deco.boxShadow, _buttonShadow, reason: key);
        expect(tester.getSize(face).height, greaterThanOrEqualTo(44));
      }
      expect(
        tester
            .getSize(
              find.descendant(
                of: _key('intro-invite-share'),
                matching: find.byType(AnimatedContainer),
              ),
            )
            .height,
        greaterThanOrEqualTo(52),
      );
      // Hoe het werkt zit in dezelfde kaart, tussen stippellijnen.
      final card = _key('intro-invite-card');
      expect(
        find.descendant(of: card, matching: _key('intro-invite-how')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.byType(StickerDivider)),
        findsNWidgets(2),
      );
      final howTitle = tester.widget<Text>(find.text('ZO WERKT HET'));
      expect(howTitle.style!.fontFamily, 'ArchivoNarrow');
    });

    testWidgets('meldingen-stap: Daan zegt de uitleg en daarna de uitkomst', (
      tester,
    ) async {
      await _openIntro(tester, askPush: true);
      for (var i = 0; i < 3; i++) {
        await _next(tester);
      }
      final step = _key('intro-step-push');
      expect(step, findsOneWidget);
      expect(_key('intro-dots-3'), findsOneWidget);
      expect(_daanSays(tester, step), startsWith('Laatste stap.'));
      _expectMainButton(tester, 'intro-push-enable');
      _expectInfoCard(
        tester,
        find.descendant(of: step, matching: _key('intro-points')),
      );

      await _tap(tester, _key('intro-push-enable'));
      final outcome = _key('intro-push-granted');
      expect(outcome, findsOneWidget);
      expect(_daanSays(tester, outcome), 'Meldingen staan aan.');
      _expectMainButton(tester, 'intro-next');
    });

    for (final dark in [false, true]) {
      testWidgets('speler: dezelfde deur, Daan heet je welkom'
          '${dark ? ' (donker)' : ''}', (tester) async {
        await _openIntro(tester, player: true, dark: dark);

        _expectDoorGround(tester, 'player-intro-screen');
        _expectMainButton(tester, 'intro-next');
        _expectLater(tester);
        // Eén stap: geen streepjes.
        expect(_key('intro-dots-0'), findsNothing);
        final step = _key('player-intro-step-rsvp');
        expect(_daanSays(tester, step), startsWith('Welkom bij Vogels 3!'));
        final card = find.descendant(of: step, matching: _key('intro-points'));
        _expectInfoCard(tester, card);
        expect(find.text('Zo meld je je aan of af'), findsOneWidget);
        for (final disc in tester.widgetList<IntroDisc>(
          find.descendant(of: card, matching: find.byType(IntroDisc)),
        )) {
          expect(disc.color, AssistjeDesign.grass);
        }
      });
    }

    testWidgets('HIG: tikvlakken, labels en contrast op de uitnodig-stap en '
        'een highlight-stap', (tester) async {
      await _openIntro(tester);
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _next(tester);
      expect(_key('intro-step-fines'), findsOneWidget);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      final later = tester.getSemantics(_key('intro-later'));
      expect(later.label, 'Later');
      expect(later, isSemantics(isButton: true));
      handle.dispose();
    }, tags: 'a11y');

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE (320×568) met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        await _openIntro(
          tester,
          askPush: true,
          size: const Size(320, 568),
          top: 20,
          bottom: 0,
          textScale: scale,
        );
        _expectDoorGround(tester, 'intro-screen');

        Future<void> checkStep(String step, String last) async {
          expect(tester.takeException(), isNull);
          expect(_key(step), findsOneWidget);
          // De onderkant van de stap is te bereiken; de knoppen blijven in
          // beeld.
          await tester.scrollUntilVisible(
            _key(last),
            100,
            scrollable: find
                .descendant(of: _key(step), matching: find.byType(Scrollable))
                .first,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.getRect(_key('intro-later')).top,
            greaterThanOrEqualTo(20),
          );
          final next = find.byWidgetPredicate(
            (w) =>
                w.key == const ValueKey('intro-next') ||
                w.key == const ValueKey('intro-push-enable'),
          );
          expect(tester.getRect(next).bottom, lessThanOrEqualTo(568));
        }

        await checkStep('intro-step-invite', 'intro-invite-how');
        for (final step in [
          'intro-step-fines',
          'intro-step-lineup',
          'intro-step-push',
        ]) {
          await _next(tester);
          await checkStep(step, 'intro-points');
        }
      });
    }
  });

  group('meldingen-sheet na een aan- of afmelding', () {
    Future<ProviderContainer> rsvp(
      WidgetTester tester, {
      bool dark = false,
    }) async {
      final push = FakePushMessaging(status: PushPermissionStatus.undecided);
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership()],
        agenda: ApiFixtures.agendaResponse(),
        overrides: _pushOverrides(push),
        setup: (http) {
          _devicesRoute(http);
          http.on(
            'PATCH /teams/3/events/412/attendance',
            200,
            ApiFixtures.attendanceResponse(status: 'present', reason: null),
          );
        },
      );
      if (dark) {
        await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      }
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is B4EventRow && w.event.id == 412,
          ),
          matching: _key('b4-rsvp-present'),
        ),
      );
      await tester.pumpAndSettle();
      final note = find.byKey(const Key('presenter-note'));
      if (note.evaluate().isNotEmpty) {
        await tester.tap(note);
        await tester.pumpAndSettle();
      }
      expect(_key('push-prompt-sheet'), findsOneWidget);
      return container;
    }

    testWidgets('licht: Daan boven de sheet, grote titel, stickerknoppen', (
      tester,
    ) async {
      await rsvp(tester);

      final above = _key('app-sheet-above');
      expect(above, findsOneWidget);
      final daan = find.descendant(
        of: above,
        matching: _key('push-prompt-daan'),
      );
      expect(daan, findsOneWidget);
      expect(
        tester.widget<DaanBubble>(daan).title,
        'Zal ik je een seintje geven?',
      );
      final sheet = _key('push-prompt-sheet');
      expect(
        find.descendant(of: sheet, matching: find.byType(IntroBadge)),
        findsNothing,
      );
      final title = tester.widget<Text>(_key('push-prompt-title'));
      expect(title.style!.fontFamily, 'ArchivoBlack');
      expect(title.data, 'Meldingen aanzetten?');
      expect(
        find.textContaining('Je telefoon vraagt daarna om toestemming.'),
        findsOneWidget,
      );
      for (final key in ['push-prompt-enable', 'push-prompt-later']) {
        final face = find.descendant(
          of: _key(key),
          matching: find.byType(AnimatedContainer),
        );
        expect(tester.getSize(face).height, greaterThanOrEqualTo(52));
        expect(_animated(tester, face).boxShadow, _buttonShadow);
      }

      await _tap(tester, _key('push-prompt-later'));
      expect(_key('push-prompt-sheet'), findsNothing);
    });

    testWidgets('donker: de oude vorm, zonder Daan erboven', (tester) async {
      await rsvp(tester, dark: true);

      expect(_key('app-sheet-above'), findsNothing);
      expect(_key('push-prompt-daan'), findsNothing);
      final sheet = _key('push-prompt-sheet');
      expect(
        find.descendant(of: sheet, matching: find.byType(IntroBadge)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.byType(IntroHeading)),
        findsOneWidget,
      );
      expect(_key('push-prompt-title'), findsNothing);
      for (final key in ['push-prompt-enable', 'push-prompt-later']) {
        final face = find.descendant(
          of: _key(key),
          matching: find.byType(AnimatedContainer),
        );
        expect(tester.getSize(face).height, 44);
      }
    });
  });
}
