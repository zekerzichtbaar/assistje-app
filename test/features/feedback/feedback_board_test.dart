import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/feedback/application/feedback_controller.dart';
import 'package:assistje/features/feedback/data/feedback_image_picker.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../team/board_test_helpers.dart';
import 'feedback_fixtures.dart';

// Feedback (`/feedback`, de meldingen, de schrijf-sheet) in licht als
// stickers: geen eigen bord, wel de zes regels van het stickervel
// (`ontwerp/Main.dc.html`) en de instellingen als naaste familie. Donker
// blijft zoals het was.

const _index = 'GET /teams/3/feedback';
const _store = 'POST /teams/3/feedback';
const _respond = 'POST /teams/3/feedback/88/responses';
const _imageUrl = 'https://assistje.test/api/v1/teams/3/feedback/88/image';

/// Een echte PNG van 1×1.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _Picker implements FeedbackImagePicker {
  PickedFeedbackImage? next;

  @override
  Future<PickedFeedbackImage?> pick() async => next;
}

/// Alle vier de statussen: opgepakt (met gesprek en afbeelding), opgelost,
/// verstuurd en niet nu.
Map<String, dynamic> _allStatuses() => {
  'data': [
    FeedbackFixtures.item(),
    FeedbackFixtures.resolvedIdea(),
    FeedbackFixtures.item(
      id: 90,
      kind: 'idea',
      body: 'Een knop voor de kantinedienst',
      status: 'new',
      imageUrl: null,
      messages: const [],
    ),
    FeedbackFixtures.item(
      id: 91,
      kind: null,
      body: 'Push om 3 uur s nachts',
      status: 'declined',
      imageUrl: null,
      messages: const [],
    ),
  ],
};

/// Start ingelogd op `/feedback`; met [size] op dat toestel (3×), met
/// [textScale] grote tekst, met [dark] in het donker. Met [image] laadt de
/// schermafbeelding van melding 88, anders de placeholder.
Future<(FakeHttpAdapter, _Picker)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? list,
  bool image = false,
  bool dark = false,
  Size? size,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final picker = _Picker();
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [ApiFixtures.membership()],
    overrides: [
      feedbackImagePickerProvider.overrideWithValue(picker),
      if (image)
        feedbackImageProvider(_imageUrl).overrideWith((ref) async => _png),
    ],
    setup: (http) {
      http.on(_index, 200, list ?? _allStatuses());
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
  unawaited(container.read(routerProvider).push(AppRoutes.feedback));
  await pumpUntilFound(tester, byKey('feedback-screen'));
  await tester.pumpAndSettle();
  return (backend.http, picker);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder get _screen => byKey('feedback-screen');
Finder get _sheet => find.byType(AppSheet);

Future<void> _openSheet(WidgetTester tester) async {
  await _tap(tester, byKey('feedback-create'));
  expect(_sheet, findsOneWidget);
}

/// Laat een eventuele toast uitlopen (geen hangende timers).
Future<void> _drainToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

int _daans([Finder? within]) => within == null
    ? find.byType(DaanBubble).evaluate().length
    : inside(within, find.byType(DaanBubble)).evaluate().length;

/// De scheve dingen onder [of] (regel 5: 2 à 3 graden). De 45 graden van
/// de (onzichtbare) knopovergang van de Scaffold telt niet mee.
int _tilts(WidgetTester tester, Finder of) =>
    tester.widgetList<Transform>(inside(of, find.byType(Transform))).where((t) {
      final sin = t.transform.storage[1].abs();
      return sin > 1e-6 && sin < 0.2;
    }).length;

/// De inkrand van de (eerste) [AppCard] in of op [of].
void _expectCardInk(WidgetTester tester, Finder of) {
  final card = find
      .descendant(of: of, matching: find.byType(AppCard), matchRoot: true)
      .first;
  final material = tester.widget<Material>(
    inside(card, find.byType(Material)).first,
  );
  final side = (material.shape! as RoundedRectangleBorder).side;
  expect(side.color, AssistjeDesign.ink);
  expect(side.width, AssistjeDesign.stickerBorder);
}

BoxDecoration _box(WidgetTester tester, Finder finder) {
  final widget = tester.widget(finder);
  return switch (widget) {
        Container(:final decoration) => decoration,
        DecoratedBox(:final decoration) => decoration,
        AnimatedContainer(:final decoration) => decoration,
        _ => throw StateError('geen vlak: $widget'),
      }!
      as BoxDecoration;
}

void main() {
  setUpAll(loadBoardFonts);

  group('scherm (licht)', () {
    testWidgets('18 van de kant, 14 ertussen; Daan één keer bovenaan, de '
        'hoofdknop 52, de lijst plat met stippellijnen', (tester) async {
      await _open(tester);
      final width = tester.getSize(_screen).width;
      final intro = tester.getRect(byKey('feedback-intro-card'));
      final list = tester.getRect(byKey('feedback-list'));
      expect(intro.left, 18);
      expect(intro.right, moreOrLessEquals(width - 18));
      expect(list.top - intro.bottom, moreOrLessEquals(14));

      expect(_daans(_screen), 1);
      final daan = tester.getRect(byKey('feedback-intro-daan'));
      expect(
        daan.bottom,
        lessThan(tester.getRect(byKey('feedback-create')).top),
      );
      expect(
        tester.widget(byKey('feedback-create')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('feedback-create')).height, 52);

      final card = byKey('feedback-list-card');
      expect(cardShadow(tester, card), isEmpty);
      _expectCardInk(tester, card);
      expect(inside(card, find.byType(StickerDivider)), findsNWidgets(3));
      expect(inside(card, find.byType(Divider)), findsNothing);
      expect(_tilts(tester, _screen), 0);
      await walkScreen(
        tester,
        inside(_screen, find.byType(Scrollable)).first,
        () => expectNoForbiddenColors(tester, _screen),
      );
    });

    testWidgets('statussen in het stickerpalet: opgepakt ijs, opgelost veld, '
        'niet nu roze, verstuurd wit', (tester) async {
      await _open(tester);
      Color fill(int id) =>
          tester.widget<SettingsTag>(byKey('feedback-status-$id')).fill;
      expect(fill(88), AssistjeDesign.ice);
      expect(fill(87), AssistjeDesign.chosenPresent);
      expect(fill(90), Colors.white);
      expect(fill(91), AssistjeDesign.chosenAbsent);
      final tag = _box(
        tester,
        inside(byKey('feedback-status-91'), find.byType(Container)).first,
      );
      expectInkBorder(tag.border);
      expect(tag.boxShadow, isNull);
      expectCond(
        tester
            .widget<Text>(
              inside(byKey('feedback-status-91'), find.byType(Text)),
            )
            .style,
      );
      // Opgelost: het vinkje als tekening.
      expect(byKey('feedback-item-87-done'), findsOneWidget);
    });

    testWidgets('gesprek: platte ballonnen (jouw reactie zon), labels cond; '
        'Reageren is een stickerknop', (tester) async {
      await _open(tester);
      final answer = _box(tester, byKey('feedback-message-120'));
      final mine = _box(tester, byKey('feedback-message-121'));
      expect(answer.color, Colors.white);
      expect(mine.color, AssistjeDesign.sun);
      expectInkBorder(answer.border);
      expectInkBorder(mine.border);
      expect(answer.boxShadow, isNull);
      expect(mine.boxShadow, isNull);
      expectCond(tester.widget<Text>(find.text('ANTWOORD')).style);
      expectCond(tester.widget<Text>(find.text('JOUW REACTIE')).style);
      expect(tester.widget(byKey('feedback-reply-88')), isA<SecondaryButton>());
    });

    testWidgets('afbeelding: geladen een sticker (inkrand, schaduw 3)', (
      tester,
    ) async {
      await _open(tester, image: true);
      final face = _box(tester, byKey('feedback-image-face-88'));
      expectLift(face.boxShadow, 3);
      final ink = _box(
        tester,
        inside(
          byKey('feedback-image-face-88'),
          find.byType(DecoratedBox),
        ).first,
      );
      expectInkBorder(ink.border);
      expectNoForbiddenColors(tester, _screen);
    });

    testWidgets('afbeelding niet beschikbaar: crème paneel zonder schaduw', (
      tester,
    ) async {
      await _open(tester);
      final panel = _box(tester, byKey('feedback-image-placeholder-88'));
      expect(panel.color, AssistjeTokens.of(tester.element(_screen)).raised);
      expectInkBorder(panel.border);
      expect(panel.boxShadow, isNull);
    });

    testWidgets('reageren: fout klein boven het veld, geen tweede Daan', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) => http.on(_respond, 500, {'message': 'Kapot.'}),
      );
      await _tap(tester, byKey('feedback-reply-88'));
      expect(
        tester.widget(byKey('feedback-reply-send-88')),
        isA<PrimaryButton>(),
      );
      expect(
        tester.widget(byKey('feedback-reply-cancel-88')),
        isA<SecondaryButton>(),
      );
      await tester.enterText(byKey('feedback-reply-body-88'), 'Nog steeds.');
      await tester.pumpAndSettle();
      await _tap(tester, byKey('feedback-reply-send-88'));
      final error = byKey('feedback-reply-error-88');
      expect(error, findsOneWidget);
      expect(
        tester.widget<Text>(inside(error, find.byType(Text))).style,
        SettingsHint.boardErrorStyle,
      );
      expect(_daans(_screen), 1);
      expectNoForbiddenColors(tester, _screen);
      await _drainToast(tester);
    });

    testWidgets('leeg: Daan bovenaan, de lege regel eronder', (tester) async {
      await _open(tester, list: FeedbackFixtures.list(empty: true));
      expect(byKey('feedback-empty'), findsOneWidget);
      expect(_daans(_screen), 1);
      expectNoForbiddenColors(tester, _screen);
    });

    testWidgets('laadfout: Daan alleen in de lege staat', (tester) async {
      await _open(
        tester,
        setup: (http) => http.on(_index, 500, {'message': 'Kapot.'}),
      );
      expect(byKey('feedback-error'), findsOneWidget);
      expect(byKey('feedback-intro-daan'), findsNothing);
      expect(_daans(_screen), 1);
      expect(byKey('feedback-create'), findsOneWidget);
    });
  });

  group('schrijf-sheet (licht)', () {
    testWidgets('etiketten als stickers (gekozen zon, tik nog eens = uit, '
        'dus met schaduw), stippellijnen, Versturen 52', (tester) async {
      await _open(tester);
      await _openSheet(tester);
      final form = byKey('feedback-compose-form');
      expect(inside(_sheet, form), findsOneWidget);
      expect(_daans(_sheet), 0);

      BoxDecoration kind(String key) =>
          _box(tester, inside(byKey(key), byKey('event-choice-face')));
      expect(kind('feedback-kind-issue').color, Colors.white);
      expectLift(kind('feedback-kind-issue').boxShadow, 3);
      await _tap(tester, byKey('feedback-kind-issue'));
      expect(kind('feedback-kind-issue').color, AssistjeDesign.sun);
      expectLift(kind('feedback-kind-issue').boxShadow, 3);
      expectInkBorder(kind('feedback-kind-issue').border);
      expect(
        tester.getSize(byKey('feedback-kind-idea')).height,
        greaterThanOrEqualTo(52),
      );

      expect(inside(form, find.byType(StickerDivider)), findsNWidgets(2));
      expect(
        tester.widget(byKey('feedback-add-image')),
        isA<SecondaryButton>(),
      );
      expect(
        tester.widget(byKey('feedback-compose-send')),
        isA<SettingsSaveButton>(),
      );
      expect(tester.getSize(byKey('feedback-compose-send')).height, 52);
      expect(
        tester.widget(byKey('feedback-compose-cancel')),
        isA<SecondaryButton>(),
      );
      expect(_tilts(tester, _sheet), 0);
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('afbeelding: verkeerd type klein in rood-inkt, gekozen een '
        'crème paneel met een stickerknop om weg te halen', (tester) async {
      final (_, picker) = await _open(tester);
      await _openSheet(tester);
      picker.next = PickedFeedbackImage(
        bytes: Uint8List(8),
        mimeType: 'image/heic',
        name: 'IMG_1.heic',
      );
      await _tap(tester, byKey('feedback-add-image'));
      expect(
        tester.widget<SettingsHint>(byKey('feedback-image-error')).error,
        isTrue,
      );
      expect(_daans(_sheet), 0);

      picker.next = PickedFeedbackImage(
        bytes: _png,
        mimeType: 'image/png',
        name: 'scherm.png',
      );
      await _tap(tester, byKey('feedback-add-image'));
      final panel = _box(tester, byKey('feedback-image-preview'));
      expect(panel.color, AssistjeTokens.of(tester.element(_sheet)).raised);
      expectInkBorder(panel.border);
      expect(panel.boxShadow, isNull);
      expect(
        find.ancestor(
          of: byKey('feedback-remove-image'),
          matching: find.byType(StickerIconButton),
        ),
        findsOneWidget,
      );
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('een 429: Daan zegt het bovenin, één keer', (tester) async {
      await _open(
        tester,
        setup: (http) => http.on(_store, 429, {'message': 'Too Many.'}),
      );
      await _openSheet(tester);
      await tester.enterText(byKey('feedback-compose-body'), 'Nog een melding');
      await tester.pumpAndSettle();
      await _tap(tester, byKey('feedback-compose-send'));
      expect(byKey('feedback-compose-error'), findsOneWidget);
      expect(_daans(_sheet), 1);
      expect(
        tester.getRect(byKey('feedback-compose-error')).bottom,
        lessThanOrEqualTo(tester.getRect(byKey('feedback-kind-issue')).top),
      );
      expectNoForbiddenColors(tester, _sheet);
    });

    testWidgets('een 422 op de tekst: klein onder het veld, geen Daan', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) => http.on(_store, 422, {
          'message': 'Ongeldig.',
          'errors': {
            'body': ['Je melding is te lang.'],
          },
        }),
      );
      await _openSheet(tester);
      await tester.enterText(byKey('feedback-compose-body'), 'Te veel tekst');
      await tester.pumpAndSettle();
      await _tap(tester, byKey('feedback-compose-send'));
      final error = tester.widget<Text>(find.text('Je melding is te lang.'));
      expect(error.style?.color, AssistjeDesign.dangerText);
      expect(_daans(_sheet), 0);
    });
  });

  group('maten', () {
    testWidgets('HIG 390×844: alles past', (tester) async {
      await _open(tester, image: true, size: const Size(390, 844));
      expect(tester.takeException(), isNull);
      await _openSheet(tester);
      expect(tester.takeException(), isNull);
    });

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE 320×568, $scale× tekst: scherm, reageren en sheet lopen '
          'niet over', (tester) async {
        final (_, picker) = await _open(
          tester,
          image: true,
          size: const Size(320, 568),
          textScale: scale,
        );
        final scrollable = inside(_screen, find.byType(Scrollable)).first;
        await walkScreen(
          tester,
          scrollable,
          () => expect(tester.takeException(), isNull),
        );
        await tester.drag(scrollable, const Offset(0, 6000));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          byKey('feedback-reply-88'),
          200,
          scrollable: scrollable,
        );
        await _tap(tester, byKey('feedback-reply-88'));
        await walkScreen(
          tester,
          scrollable,
          () => expect(tester.takeException(), isNull),
        );
        await tester.drag(scrollable, const Offset(0, 8000));
        await tester.pumpAndSettle();

        await _openSheet(tester);
        picker.next = PickedFeedbackImage(
          bytes: _png,
          mimeType: 'image/png',
          name: 'een-heel-lange-bestandsnaam-van-de-schermafbeelding.png',
        );
        final sheetScroll = inside(_sheet, find.byType(Scrollable)).first;
        await tester.scrollUntilVisible(
          byKey('feedback-add-image'),
          200,
          scrollable: sheetScroll,
        );
        await _tap(tester, byKey('feedback-add-image'));
        await tester.drag(sheetScroll, const Offset(0, 6000));
        await tester.pumpAndSettle();
        await walkScreen(
          tester,
          sheetScroll,
          () => expect(tester.takeException(), isNull),
        );
      });
    }
  });

  group('donker = de oude vorm', () {
    testWidgets('SectionCard, StickerTag, PrimaryButton, geen Daan', (
      tester,
    ) async {
      await _open(tester, dark: true);
      expect(
        find.ancestor(
          of: byKey('feedback-tile-88'),
          matching: find.byType(SectionCard),
        ),
        findsOneWidget,
      );
      expect(byKey('feedback-list-card'), findsNothing);
      expect(tester.widget(byKey('feedback-create')), isA<PrimaryButton>());
      expect(
        tester.widget(byKey('feedback-status-88')),
        isNot(isA<SettingsTag>()),
      );
      expect(find.byType(SettingsTag), findsNothing);
      expect(find.byType(DaanBubble), findsNothing);
      expect(byKey('feedback-item-87-done'), findsNothing);

      await _openSheet(tester);
      expect(
        tester.widget(byKey('feedback-compose-send')),
        isA<PrimaryButton>(),
      );
      expect(
        tester.widget(byKey('feedback-add-image')),
        isNot(isA<SecondaryButton>()),
      );
      expect(inside(_sheet, find.byType(StickerDivider)), findsNothing);
      expect(find.byType(DaanBubble), findsNothing);
    });
  });
}
