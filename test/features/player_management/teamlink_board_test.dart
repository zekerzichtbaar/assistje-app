import 'dart:convert';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'pm_fixtures.dart';

// De teamlink (`/teamlink`) en zijn QR-sheet in licht als stickers: geen
// eigen bord, wel de zes regels van het stickervel. Donker blijft zoals het
// was; de QR staat in beide op wit.

const _link = 'GET /teams/3/teamlink';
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

/// Start ingelogd als trainer van team 3 en opent `/teamlink`; met [size]
/// op een ander toestel (3×), met [textScale] grotere tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  String state = 'active',
  Map<String, dynamic>? membership,
  bool dark = false,
  Size? size,
  double textScale = 1,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership ?? PmFixtures.trainerMembership()],
    setup: (http) => http.on(_link, 200, PmFixtures.teamLink(state: state)),
  );
  if (size != null) tester.view.physicalSize = size * 3;
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  container.read(routerProvider).go(AppRoutes.teamlink);
  // Licht staat Daan altijd bovenaan; op een klein scherm met grote tekst
  // is de lijst eronder nog niet gebouwd.
  await pumpUntilFound(tester, _key(dark ? 'tl-joined' : 'tl-daan'));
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

/// Het vlak van een stickerknop ([AppButtonBase]) onder [button].
BoxDecoration _buttonFace(WidgetTester tester, Finder button) =>
    tester
            .widget<AnimatedContainer>(
              _in(button, find.byType(AnimatedContainer)).first,
            )
            .decoration!
        as BoxDecoration;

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

/// Tailwind-tinten (`StatusColors`) en de oude rood-/grijsinkt: horen in
/// licht niet op de teamlink. `red700` is `dangerText` (de letter van
/// "Link intrekken") en mag.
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

  for (final element in _in(
    of,
    find.byWidgetPredicate((_) => true),
  ).evaluate()) {
    final w = element.widget;
    if (w is Container) {
      decoration(w.decoration);
      if (w.color != null) colors.add(w.color!);
    } else if (w is AnimatedContainer) {
      decoration(w.decoration);
    } else if (w is DecoratedBox) {
      decoration(w.decoration);
    } else if (w is Text) {
      if (w.style?.color != null) colors.add(w.style!.color!);
    } else if (w is SelectableText) {
      if (w.style?.color != null) colors.add(w.style!.color!);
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
  expect(found, isNot(contains(t.line)));
  expect(found, isNot(contains(t.lineSoft)));
}

void main() {
  setUpAll(_loadFonts);

  group('teamlink (licht)', () {
    testWidgets('18 van de kant, 14 tussen de blokken', (tester) async {
      await _open(tester);
      final daan = tester.getRect(_key('tl-daan'));
      final card = tester.getRect(_key('tl-active'));
      final joined = tester.getRect(_key('tl-joined'));
      expect(card.left, 18);
      expect(card.right, 600 - 18);
      expect(joined.left, 18);
      expect(card.top - daan.bottom, moreOrLessEquals(14));
      expect(joined.top - card.bottom, moreOrLessEquals(14));
    });

    testWidgets('Daan legt uit, de enige Daan; de uitleg staat niet meer in '
        'de kaart', (tester) async {
      await _open(tester);
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(
        _in(
          _key('tl-daan'),
          find.textContaining('Plak deze link in de groepsapp.'),
        ),
        findsOneWidget,
      );
      expect(
        _in(
          _key('tl-active'),
          find.textContaining('Plak deze link in de groepsapp.'),
        ),
        findsNothing,
      );
    });

    testWidgets('de link: platte kaart, de url crème met inkrand, delen 52 '
        'in de clubkleur, de rest witte stickers met schaduw', (tester) async {
      await _open(tester);
      expect(_cardShadow(tester, _key('tl-active')), isEmpty);
      final url = _box(tester, _key('tl-url-box'));
      expect(url.color, _cream);
      _expectInk(url.border);
      expect(url.boxShadow, isNull);

      final share = _key('tl-share');
      expect(tester.widget(share), isA<PrimaryButton>());
      expect(tester.getSize(share).height, 52);
      _expectLift(_buttonFace(tester, share).boxShadow, 3);
      for (final key in ['tl-copy', 'tl-show-qr', 'tl-rotate']) {
        expect(tester.widget(_key(key)), isA<SecondaryButton>(), reason: key);
        final face = _buttonFace(tester, _key(key));
        expect(face.color, Colors.white, reason: key);
        _expectInk(face.border);
        _expectLift(face.boxShadow, 3);
      }
      // Intrekken: wit met de letter van gevaar, nooit vol rood.
      expect(tester.widget(_key('tl-revoke')), isA<DangerButton>());
      expect(_buttonFace(tester, _key('tl-revoke')).color, Colors.white);
      expect(
        _in(_key('teamlink-screen'), find.byType(TextButton)),
        findsNothing,
      );
      // Knoppen | verloopdatum en vernieuwen.
      expect(
        _in(_key('tl-active'), find.byType(StickerDivider)),
        findsOneWidget,
      );
    });

    testWidgets('binnengekomen: sectiekop en platte kaart met '
        'stippellijnen; rijen 700 15 met rol en datum 13', (tester) async {
      await _open(tester);
      expect(tester.widget(_key('tl-joined')), isA<SettingsSection>());
      expect(find.text('VIA DE LINK BINNENGEKOMEN'), findsOneWidget);
      expect(_cardShadow(tester, _key('tl-joined')), isEmpty);
      expect(
        _in(_key('tl-joined'), find.byType(StickerDivider)),
        findsOneWidget,
      );
      final name = tester.widget<Text>(
        _in(_key('tl-joined-40'), find.text('Linda Lid')),
      );
      expect(name.style!.fontWeight, FontWeight.w700);
      expect(name.style!.fontSize, 15);
      final role = tester.widget<Text>(
        find.textContaining('Toeschouwer · 8 oktober'),
      );
      expect(role.style!.fontSize, 13);
    });

    testWidgets('kleuren: geen rood, amber of grijze lijnen', (tester) async {
      await _open(tester);
      _expectNoForbidden(tester, _key('teamlink-screen'));
    });

    testWidgets('ingetrokken: Daan zegt wat er is, roze rondje, nieuwe link '
        'maken is de hoofdknop van 52', (tester) async {
      await _open(tester, state: 'revoked');
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(
        _in(
          _key('tl-daan'),
          find.textContaining('Niemand kan zich nog aanmelden'),
        ),
        findsOneWidget,
      );
      final card = _key('tl-revoked');
      expect(_cardShadow(tester, card), isEmpty);
      final disc = _box(tester, _key('tl-state-disc'));
      expect(disc.color, AssistjeDesign.chosenAbsent);
      _expectInk(disc.border);
      final create = _key('tl-create');
      expect(tester.widget(create), isA<PrimaryButton>());
      expect(tester.getSize(create).height, 52);
      _expectNoForbidden(tester, _key('teamlink-screen'));
    });

    testWidgets('verlopen: Daan met de termijn, perzik rondje', (tester) async {
      await _open(tester, state: 'expired');
      expect(
        _in(_key('tl-daan'), find.textContaining('werkt 90 dagen')),
        findsOneWidget,
      );
      expect(_box(tester, _key('tl-state-disc')).color, AssistjeDesign.peach);
      expect(_key('tl-create'), findsOneWidget);
    });

    testWidgets('demo: alleen-lezen als crème paneel, geen vernieuwen', (
      tester,
    ) async {
      await _open(tester, membership: PmFixtures.trainerMembership(demo: true));
      final panel = _box(
        tester,
        _in(_key('tl-read-only'), _key('settings-notice-panel')),
      );
      expect(panel.color, _cream);
      _expectInk(panel.border);
      expect(panel.boxShadow, isNull);
      expect(_key('tl-rotate'), findsNothing);
      expect(_key('tl-revoke'), findsNothing);
      expect(find.byType(DaanBubble), findsOneWidget);
    });

    testWidgets('QR-sheet: de QR op wit in een sticker met inkrand zonder '
        'schaduw, met tl-qr en zijn label', (tester) async {
      await _open(tester);
      await _tap(tester, _key('tl-show-qr'));
      final qr = tester.widget<QrImageView>(_key('tl-qr'));
      expect(qr.backgroundColor, Colors.white);
      expect(qr.semanticsLabel, 'QR-code naar de teamlink van Vogels 3');
      final face = _box(tester, _key('tl-qr-face'));
      expect(face.color, Colors.white);
      _expectInk(face.border);
      expect(face.boxShadow, isNull);
      expect(face.borderRadius, BorderRadius.circular(18));
      expect(find.byType(AppSheet), findsOneWidget);
      // De sheet zelf praat niet: alleen de Daan van het scherm.
      expect(_in(find.byType(AppSheet), find.byType(DaanBubble)), findsNothing);
    });

    testWidgets('HIG: tikvlakken, labels en contrast op het scherm en de '
        'QR-sheet (390×844)', (tester) async {
      await _open(tester, size: const Size(390, 844));
      final handle = tester.ensureSemantics();
      Future<void> audit() async {
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      await audit();
      await _tap(tester, _key('tl-show-qr'));
      await audit();
      handle.dispose();
    }, tags: 'a11y');

    for (final scale in [2.0, 3.12]) {
      testWidgets('SE (320×568) met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        await _open(tester, size: const Size(320, 568), textScale: scale);
        expect(tester.takeException(), isNull);
        final list = _in(
          _key('teamlink-screen'),
          find.byType(Scrollable),
        ).first;
        for (final key in ['tl-copy', 'tl-revoke', 'tl-joined-51']) {
          await tester.scrollUntilVisible(_key(key), 200, scrollable: list);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: key);
        }
        // Grote tekst: kopiëren en QR onder elkaar.
        expect(
          tester.getRect(_key('tl-show-qr')).top,
          greaterThan(tester.getRect(_key('tl-copy')).bottom),
        );

        await tester.scrollUntilVisible(
          _key('tl-show-qr'),
          -200,
          scrollable: list,
        );
        await tester.pumpAndSettle();
        await tester.tap(_key('tl-show-qr'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_key('tl-qr'), findsOneWidget);
      });

      testWidgets('SE (320×568) met grote tekst ($scale×), verlopen: niets '
          'loopt over', (tester) async {
        await _open(
          tester,
          state: 'expired',
          size: const Size(320, 568),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          _key('tl-create'),
          200,
          scrollable: _in(
            _key('teamlink-screen'),
            find.byType(Scrollable),
          ).first,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('teamlink (donker)', () {
    testWidgets('de oude vorm: 12 van de kant, geen Daan, uitleg in de '
        'kaart, tekstknoppen, de QR op wit', (tester) async {
      await _open(tester, dark: true);
      expect(tester.getRect(_key('tl-active')).left, 12);
      final card = tester.getRect(_key('tl-active'));
      final joined = tester.getRect(_key('tl-joined'));
      expect(joined.top - card.bottom, moreOrLessEquals(12));
      expect(_key('tl-daan'), findsNothing);
      expect(find.byType(DaanBubble), findsNothing);
      expect(
        _in(
          _key('tl-active'),
          find.textContaining('Plak deze link in de groepsapp.'),
        ),
        findsOneWidget,
      );
      expect(tester.widget(_key('tl-rotate')), isA<TextButton>());
      expect(tester.widget(_key('tl-revoke')), isA<TextButton>());
      expect(tester.widget(_key('tl-joined')), isA<AppCard>());
      expect(_key('tl-url-box'), findsNothing);

      await _tap(tester, _key('tl-show-qr'));
      final face = _box(tester, _key('tl-qr-face'));
      expect(face.color, Colors.white);
      expect(face.border, isNull);
      expect(
        tester.widget<QrImageView>(_key('tl-qr')).backgroundColor,
        Colors.white,
      );
    });

    testWidgets('ingetrokken: de uitleg in de kaart', (tester) async {
      await _open(tester, state: 'revoked', dark: true);
      expect(_key('tl-state-disc'), findsNothing);
      expect(
        _in(
          _key('tl-revoked'),
          find.textContaining('Niemand kan zich nog aanmelden'),
        ),
        findsOneWidget,
      );
    });
  });
}
