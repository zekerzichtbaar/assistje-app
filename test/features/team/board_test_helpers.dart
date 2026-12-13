import 'dart:convert';

import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Gedeeld door de bordtests van Team, het spelerdetail en de
// afwezigheidsschermen (ronde zonder bord): echte fonts, de kleurenveger en
// het meten van schaduwen.

/// De echte fonts (Figtree, Archivo), zodat de maten kloppen.
Future<void> loadBoardFonts() async {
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

Finder byKey(String key) => find.byKey(ValueKey(key));

Finder inside(Finder of, Finder matching) =>
    find.descendant(of: of, matching: matching);

/// Tailwind-tinten (`StatusColors`) en de oude rood-inkt: horen in licht
/// niet op deze schermen. `red700` ontbreekt bewust: dat is ook
/// `AssistjeDesign.dangerText`, de toegestane letter van een veldfout.
final Set<Color> forbiddenLight = <Color>{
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
  StatusColors.amber900,
  StatusColors.sky500,
  const Color(0x26EF4444),
  const Color(0xFF7F1D1D),
};

/// Alle kleuren van vlakken, randen, letters en iconen onder [of].
Set<Color> colorsUnder(WidgetTester tester, Finder of) {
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

  for (final element in inside(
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
    } else if (w is AppIcon) {
      if (w.color != null) colors.add(w.color!);
    } else if (w is Material) {
      if (w.color != null) colors.add(w.color!);
      final shape = w.shape;
      if (shape is RoundedRectangleBorder) colors.add(shape.side.color);
    } else if (w is ListTile) {
      if (w.tileColor != null) colors.add(w.tileColor!);
    }
  }
  return colors;
}

/// Geen rood, geen Tailwind-tinten en geen grijze haarlijnen
/// (`t.line`/`t.lineSoft`) onder [of].
void expectNoForbiddenColors(WidgetTester tester, Finder of) {
  final t = AssistjeTokens.of(tester.element(of));
  final found = colorsUnder(tester, of);
  expect(found.intersection(forbiddenLight), isEmpty);
  expect(found, isNot(contains(t.line)));
  expect(found, isNot(contains(t.lineSoft)));
}

/// Loopt de lijst [scrollable] helemaal af en houdt [check] bij elke stap.
Future<void> walkScreen(
  WidgetTester tester,
  Finder scrollable,
  void Function() check,
) async {
  check();
  for (var i = 0; i < 40; i++) {
    final position = tester.state<ScrollableState>(scrollable).position;
    if (position.pixels >= position.maxScrollExtent) break;
    await tester.drag(scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    check();
  }
}

/// De schaduw van de (eerste) [AppCard] in of op [of]; licht: leeg = plat.
List<BoxShadow> cardShadow(WidgetTester tester, Finder of) {
  final card = find
      .descendant(of: of, matching: find.byType(AppCard), matchRoot: true)
      .first;
  final lift = tester.widget<AnimatedContainer>(
    inside(card, find.byType(AnimatedContainer)).first,
  );
  return (lift.decoration! as BoxDecoration).boxShadow ?? const [];
}

/// Een harde inktschaduw van [depth] naar rechtsonder, zonder blur.
void expectLift(List<BoxShadow>? shadow, double depth) {
  expect(shadow, hasLength(1));
  expect(shadow!.single.color, AssistjeDesign.ink);
  expect(shadow.single.offset, Offset(depth, depth));
  expect(shadow.single.blurRadius, 0);
}

/// Een inkrand van 1,5.
void expectInkBorder(BoxBorder? border) {
  final b = border! as Border;
  expect(b.top.color, AssistjeDesign.ink);
  expect(b.top.width, AssistjeDesign.stickerBorder);
}

/// De smalle hoofdletter (Archivo Narrow).
void expectCond(TextStyle? style) {
  expect(style?.fontFamily, 'ArchivoNarrow');
}
