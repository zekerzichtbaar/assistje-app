import 'dart:async';
import 'dart:convert';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/event/presentation/widgets/event_sticker.dart';
import 'package:assistje/features/training_teams/presentation/widgets/training_teams_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'training_teams_fixtures.dart';

// De partijvorm (`/events/:id/teams`) in licht als stickers: geen eigen
// bord, wel de zes regels van het stickervel (`ontwerp/Main.dc.html`).
// Donker blijft zoals het was.

const _base = '/teams/3/events/512/teams';
const _index = 'GET $_base';

Map<String, dynamic> _trainer() => {
  ...ApiFixtures.membership(role: 'trainer'),
  'sport': {
    'key': 'football',
    'positions': {'K': 'Keeper', 'MF': 'Middenvelder'},
  },
};

/// Nog geen indeling: iedereen op de bank.
Map<String, dynamic> _undrawn() => TrainingTeamsFixtures.screen(
  players: TrainingTeamsFixtures.benchPlayers(),
  scores: {},
);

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

/// Start ingelogd als trainer en opent de partijvorm; met [size] op dat
/// toestel (3×), met [textScale] grote tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? data,
  bool dark = false,
  Size? size,
  double textScale = 1,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [_trainer()],
    setup: (http) =>
        http.on(_index, 200, data ?? TrainingTeamsFixtures.screen()),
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
    container.read(routerProvider).push('${AppRoutes.event(512)}/teams'),
  );
  await pumpUntilFound(tester, _key('training-teams-screen'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _in(Finder of, Finder matching) =>
    find.descendant(of: of, matching: matching);

Finder get _scrollable =>
    _in(_key('training-teams-screen'), find.byType(Scrollable)).first;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Sluit het sheet waar [inside] in staat.
Future<void> _closeSheet(WidgetTester tester, Finder inside) async {
  Navigator.of(tester.element(inside)).pop();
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
  expect(shadow.single.offset, Offset(depth, depth));
  expect(shadow.single.blurRadius, 0);
}

void _expectFlat(List<BoxShadow>? shadow) =>
    expect(shadow ?? const <BoxShadow>[], isEmpty);

void _expectCond(WidgetTester tester, String text, double size) {
  final style = tester.widget<Text>(find.text(text)).style!;
  expect(style.fontFamily, 'ArchivoNarrow', reason: text);
  expect(style.fontSize, size, reason: text);
  expect(style.color, AssistjeDesign.ink, reason: text);
}

/// Tailwind-tinten (`StatusColors`), de oude ploegkleuren van het web en
/// de rood-/grijsinkt: horen in licht niet op de partijvorm.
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
  for (final side in SideStyle.palette) ...[
    side.dot,
    side.text,
    side.soft,
    side.darkText,
  ],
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
    } else if (w is ColoredBox) {
      colors.add(w.color);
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

/// Terug naar boven (zonder te verversen).
Future<void> _toTop(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, -300, scrollable: _scrollable);
  await tester.pumpAndSettle();
}

int _daans() => find.byType(DaanBubble).evaluate().length;

void main() {
  setUpAll(_loadFonts);

  group('partijvorm (licht)', () {
    testWidgets('18 van de kant, 14 tussen de kaarten; kaarten plat met de '
        'kop in cond 14', (tester) async {
      await _open(tester);
      final board = tester.getRect(_key('training-board'));
      final result = tester.getRect(_key('training-result'));
      expect(board.left, 18);
      expect(result.left, 18);
      expect(result.top - board.bottom, moreOrLessEquals(14));
      for (final key in ['training-board', 'training-result']) {
        expect(_cardShadow(tester, _key(key)), isEmpty, reason: key);
      }
      _expectCond(tester, 'INDELING', 14);
      _expectCond(tester, 'UITSLAG', 14);
      await tester.scrollUntilVisible(
        _key('training-scoring'),
        300,
        scrollable: _scrollable,
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(_key('training-scoring')).left, 18);
      expect(_cardShadow(tester, _key('training-scoring')), isEmpty);
      _expectCond(tester, 'PUNTEN', 14);
    });

    testWidgets('ploegen als kaarten in hun stickerkleur (plat), spelers '
        'als witte stickers met schaduw; de kop wordt pas een sticker als '
        'er iemand opgelicht is', (tester) async {
      await _open(tester);
      final a = tester.widget<Container>(_key('training-side-a'));
      final b = tester.widget<Container>(_key('training-side-b'));
      final aBox = a.decoration! as BoxDecoration;
      final bBox = b.decoration! as BoxDecoration;
      expect(aBox.color, AssistjeDesign.ice);
      expect(bBox.color, AssistjeDesign.peach);
      _expectInk(aBox.border);
      _expectFlat(aBox.boxShadow);
      // Zes ploegen, zes verschillende kleuren.
      expect(
        SideStyle.palette.map((s) => s.sticker).toSet(),
        hasLength(SideStyle.palette.length),
      );

      final kees = _face(tester, _key('training-player-37'));
      expect(kees.color, Colors.white);
      _expectInk(kees.border);
      _expectLift(kees.boxShadow, 2);
      expect(tester.getSize(_key('training-player-37')).height, 44);
      final tim = _face(tester, _key('training-player-52'));
      _expectLift(tim.boxShadow, 2);
      // Op de bank zo smal als de naam.
      expect(
        tester.getSize(_key('training-player-52')).width,
        lessThan(tester.getSize(_key('training-bench')).width / 2),
      );

      // Nog niemand opgelicht: de kop is een label zonder vlak.
      expect(
        _in(_key('training-side-header-b'), _key('event-choice-face')),
        findsNothing,
      );
      _expectCond(tester, 'TEAM 1', 12);

      await _tap(tester, _key('training-player-37'));
      expect(
        _face(tester, _key('training-player-37')).color,
        AssistjeDesign.sun,
      );
      final header = _face(tester, _key('training-side-header-b'));
      expect(header.color, Colors.white);
      _expectInk(header.border);
      _expectLift(header.boxShadow, 2);
      _expectLift(_face(tester, _key('training-bench-header')).boxShadow, 2);
    });

    testWidgets('uitslag: snelknoppen in de ploegkleur met schaduw, stip met '
        'inkrand, steppers als stickers, de stand in Archivo Black', (
      tester,
    ) async {
      await _open(tester);
      final won = _face(tester, _key('training-won-a'));
      expect(won.color, AssistjeDesign.ice);
      _expectInk(won.border);
      _expectLift(won.boxShadow, 3);
      expect(_face(tester, _key('training-won-b')).color, AssistjeDesign.peach);
      expect(_face(tester, _key('training-won-draw')).color, Colors.white);

      final dot = tester.widget<EventStickerDot>(
        _in(_key('training-score-a'), find.byType(EventStickerDot)),
      );
      expect(dot.color, AssistjeDesign.ice);

      final up = _face(tester, _key('training-score-a-up'));
      expect(up.color, Colors.white);
      _expectLift(up.boxShadow, 2);
      expect(tester.getSize(_key('training-score-a-up')), const Size(44, 44));
      // Team 2 staat op 0: omlaag kan niet, dus plat.
      _expectFlat(_face(tester, _key('training-score-b-down')).boxShadow);

      final value = tester.widget<Text>(_key('training-score-a-value'));
      expect(value.data, '3');
      expect(value.style!.fontFamily, 'ArchivoBlack');

      final saved = _key('training-result-saved');
      expect(tester.widget(saved), isA<EventStickerTag>());
      expect(
        tester.widget<EventStickerTag>(saved).background,
        AssistjeDesign.chosenPresent,
      );
    });

    testWidgets('acties: allemaal stickerknoppen, ook Wissen; puntenlijst: '
        'weghalen 44 met schaduw, terugzetten als sticker', (tester) async {
      await _open(tester);
      for (final key in [
        'training-redraw',
        'training-open-strengths',
        'training-open-setup',
        'training-copy',
        'training-clear',
      ]) {
        expect(
          _in(_key(key), find.byType(AppButtonBase)),
          findsOneWidget,
          reason: key,
        );
      }
      expect(
        _in(_key('training-teams-screen'), find.byType(TextButton)),
        findsNothing,
      );

      await tester.scrollUntilVisible(
        _key('training-include-60'),
        300,
        scrollable: _scrollable,
      );
      await tester.pumpAndSettle();
      final exclude = _key('training-exclude-37');
      expect(tester.getSize(exclude), const Size(44, 44));
      expect(
        find.ancestor(of: exclude, matching: find.byType(StickerIconButton)),
        findsOneWidget,
      );
      expect(
        _in(_key('training-teams-screen'), find.byType(IconButton)),
        findsNothing,
      );
      _expectLift(_face(tester, _key('training-include-60')).boxShadow, 2);
      final points = tester.widget<Text>(_key('training-scoring-37-points'));
      expect(points.style!.fontFamily, 'ArchivoNarrow');
      _expectCond(tester, 'TELT NIET MEE', 12);
    });

    testWidgets('kleurensweep: geen Tailwind-tinten, geen webkleuren van '
        'de ploegen, geen grijze lijnen; met ploegen geen Daan', (
      tester,
    ) async {
      await _open(tester);
      expect(_daans(), 0);
      await _walk(
        tester,
        () => _expectNoForbidden(tester, _key('training-teams-screen')),
      );
    });

    testWidgets('nog geen indeling: Daan zegt het (zonder kaart), de knoppen '
        'eronder; één Daan', (tester) async {
      await _open(tester, data: _undrawn());
      final prompt = _key('training-draw-prompt');
      expect(_in(prompt, _key('training-draw-daan')), findsOneWidget);
      expect(_in(prompt, find.textContaining('3 aanwezig')), findsOneWidget);
      expect(_in(prompt, find.byType(AppCard)), findsNothing);
      expect(_in(prompt, _key('training-open-setup')), findsOneWidget);
      expect(_in(prompt, _key('training-open-strengths')), findsOneWidget);
      expect(_daans(), 1);
      _expectNoForbidden(tester, _key('training-teams-screen'));
    });

    testWidgets('instel-sheet: labels cond 12, stippellijn, aantallen als '
        'stickers, de gekozen basis met een veldgroen vinkje, Indelen 52, '
        'geen Daan', (tester) async {
      await _open(tester);
      await _tap(tester, _key('training-open-setup'));
      final sheet = _key('training-setup-sheet');
      expect(sheet, findsOneWidget);
      _expectCond(tester, 'AANTAL TEAMS', 12);
      _expectCond(tester, 'VERDELEN OP', 12);
      expect(_in(sheet, find.byType(StickerDivider)), findsOneWidget);

      final two = _face(tester, _key('training-setup-count-2'));
      expect(two.color, AssistjeDesign.sun);
      _expectLift(two.boxShadow, 2);
      final three = _face(tester, _key('training-setup-count-3'));
      expect(three.color, Colors.white);
      _expectInk(three.border);
      // Vier ploegen met drie aanwezigen kan niet: plat.
      _expectFlat(_face(tester, _key('training-setup-count-4')).boxShadow);

      final check = tester.widget<Container>(
        _in(_key('training-basis-check'), find.byType(Container)).first,
      );
      final checkBox = check.decoration! as BoxDecoration;
      expect(checkBox.color, AssistjeDesign.grass);
      expect(checkBox.shape, BoxShape.circle);
      _expectInk(checkBox.border);
      expect(
        _in(_key('training-basis-strength'), _key('training-basis-check')),
        findsOneWidget,
      );
      _expectLift(_face(tester, _key('training-basis-random')).boxShadow, 2);

      expect(tester.getSize(_key('training-setup-draw')).height, 52);
      expect(find.byType(DaanBubble), findsNothing);
      final appSheet = find.ancestor(
        of: sheet,
        matching: find.byType(AppSheet),
      );
      _expectNoForbidden(tester, appSheet);
    });

    testWidgets('sterktes-sheet: Daan legt het uit bovenin, stippellijnen '
        'tussen de spelers, cijfers als stickers; gekozen zon-geel', (
      tester,
    ) async {
      await _open(tester);
      await _tap(tester, _key('training-open-strengths'));
      final sheet = _key('training-strength-sheet');
      expect(_in(sheet, find.byType(DaanBubble)), findsOneWidget);
      expect(_daans(), 1);
      expect(
        tester.getRect(_in(sheet, find.byType(DaanBubble))).bottom,
        lessThan(tester.getRect(_key('training-strength-37')).top),
      );
      // Drie spelers: twee stippellijnen.
      expect(_in(sheet, find.byType(StickerDivider)), findsNWidgets(2));

      final four = _face(tester, _key('training-strength-37-4'));
      expect(four.color, AssistjeDesign.sun);
      _expectLift(four.boxShadow, 2);
      final one = _face(tester, _key('training-strength-37-1'));
      expect(one.color, Colors.white);
      _expectInk(one.border);
      expect(
        tester.getSize(_key('training-strength-37-1')),
        const Size(44, 44),
      );
      final appSheet = find.ancestor(
        of: sheet,
        matching: find.byType(AppSheet),
      );
      _expectNoForbidden(tester, appSheet);
    });

    testWidgets('HIG: tikvlakken, labels en contrast op het scherm en de '
        'twee sheets', (tester) async {
      await _open(tester, size: const Size(390, 844));
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _tap(tester, _key('training-open-setup'));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await _closeSheet(tester, _key('training-setup-sheet'));

      await _tap(tester, _key('training-open-strengths'));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    }, tags: 'a11y');

    testWidgets('HIG: nog geen indeling', (tester) async {
      await _open(tester, data: _undrawn(), size: const Size(390, 844));
      final handle = tester.ensureSemantics();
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
        // Iemand opgelicht: de koppen worden stickers.
        await _tap(tester, _key('training-player-37'));
        expect(tester.takeException(), isNull);
        await _walk(tester, () => expect(tester.takeException(), isNull));

        // De twee sheets: tot onderaan, dan weer dicht.
        await _toTop(tester, _key('training-open-setup'));
        await _tap(tester, _key('training-open-setup'));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(_key('training-setup-draw'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _closeSheet(tester, _key('training-setup-sheet'));

        await _tap(tester, _key('training-open-strengths'));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(_key('training-strength-52-5'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('SE (320×568) met grote tekst ($scale×), nog geen '
          'indeling: niets loopt over', (tester) async {
        await _open(
          tester,
          data: _undrawn(),
          size: const Size(320, 568),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        await _walk(tester, () => expect(tester.takeException(), isNull));
      });
    }
  });

  group('partijvorm (donker)', () {
    testWidgets('de oude vorm', (tester) async {
      await _open(tester, dark: true);
      final t = AssistjeTokens.of(tester.element(_key('training-board')));
      expect(tester.getRect(_key('training-board')).left, 12);
      expect(find.text('Indeling'), findsOneWidget);
      expect(find.text('INDELING'), findsNothing);

      final a = tester.widget<Container>(_key('training-side-a'));
      expect(a.decoration, isNull);
      expect(a.color, t.surface);
      expect(tester.widget(_key('training-player-37')), isA<InkWell>());
      expect(tester.widget(_key('training-side-header-b')), isA<InkWell>());
      expect(tester.widget(_key('training-clear')), isA<TextButton>());
      expect(find.byType(EventChoiceSticker), findsNothing);
      expect(find.byType(DaanBubble), findsNothing);

      final saved = tester.widget<Text>(_key('training-result-saved'));
      expect(saved.style!.color, StatusColors.emerald400);
      final won = tester.widget<Material>(
        _in(_key('training-won-a'), find.byType(Material)).first,
      );
      expect(won.color, SideStyle.of(1).dot.withValues(alpha: 0.15));

      await tester.scrollUntilVisible(
        _key('training-exclude-37'),
        300,
        scrollable: _scrollable,
      );
      await tester.pumpAndSettle();
      expect(tester.widget(_key('training-exclude-37')), isA<IconButton>());
    });

    testWidgets('nog geen indeling: de kaart met het schudicoon, geen Daan', (
      tester,
    ) async {
      await _open(tester, dark: true, data: _undrawn());
      final prompt = _key('training-draw-prompt');
      expect(tester.widget(prompt), isA<AppCard>());
      expect(
        _in(
          prompt,
          find.byWidgetPredicate(
            (w) => w is Glyph && w.name == GlyphName.shuffle && w.size == 40,
          ),
        ),
        findsOneWidget,
      );
      expect(find.byType(DaanBubble), findsNothing);
    });

    testWidgets('de sheets: oude knoppen, uitleg als gewone regel', (
      tester,
    ) async {
      await _open(tester, dark: true);
      await _tap(tester, _key('training-open-setup'));
      expect(find.text('Aantal teams'), findsOneWidget);
      expect(
        _in(_key('training-setup-sheet'), find.byType(StickerDivider)),
        findsNothing,
      );
      expect(
        _in(_key('training-setup-count-3'), find.byType(InkWell)),
        findsOneWidget,
      );
      expect(tester.widget(_key('training-basis-check')), isA<PhosphorIcon>());
      expect(tester.widget(_key('training-setup-draw')), isA<PrimaryButton>());
      await _closeSheet(tester, _key('training-setup-sheet'));

      await _tap(tester, _key('training-open-strengths'));
      expect(find.byType(DaanBubble), findsNothing);
      expect(
        _in(_key('training-strength-sheet'), find.byType(StickerDivider)),
        findsNothing,
      );
      expect(
        _in(_key('training-strength-37-4'), find.byType(InkWell)),
        findsOneWidget,
      );
    });
  });
}
