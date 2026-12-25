import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Kaarten liggen plat (stickervel, regel 2): een inkrand van 1,5 en ronding
// 18 op de `Material` van de [AppCard], zonder schaduw. Schaduw is voor
// knoppen.

/// Het vlak (de `Material`) van de (eerste) [AppCard] in of op [of].
Finder appCardFace(Finder of) {
  final card = find
      .descendant(of: of, matching: find.byType(AppCard), matchRoot: true)
      .first;
  return find.descendant(of: card, matching: find.byType(Material)).first;
}

/// De (eerste) [AppCard] in of op [of] ligt plat met inkrand: een inkrand van
/// 1,5 en ronding [radius] op zijn `Material`, geen elevation en tussen [of]
/// en dat vlak geen enkele `BoxShadow`. Met [tappable] ook of de kaart wel of
/// niet tikbaar is.
void expectFlatCard(
  WidgetTester tester,
  Finder of, {
  bool? tappable,
  double radius = AssistjeDesign.cardRadius,
  String? reason,
}) {
  final face = appCardFace(of);
  final material = tester.widget<Material>(face);
  final shape = material.shape! as RoundedRectangleBorder;
  expect(shape.side.color, AssistjeDesign.ink, reason: reason);
  expect(shape.side.width, AssistjeDesign.stickerBorder, reason: reason);
  expect(shape.borderRadius, BorderRadius.circular(radius), reason: reason);
  expect(material.elevation, 0, reason: reason);
  expect(
    find.descendant(
      of: of,
      matching: find.ancestor(
        of: face,
        matching: find.byWidgetPredicate(_lifts),
      ),
      matchRoot: true,
    ),
    findsNothing,
    reason: reason,
  );
  if (tappable != null) {
    final card = find
        .descendant(of: of, matching: find.byType(AppCard), matchRoot: true)
        .first;
    expect(
      tester.widget<AppCard>(card).onTap != null,
      tappable,
      reason: reason,
    );
  }
}

/// Tekent [w] een schaduw (een `BoxDecoration` met `boxShadow`)?
bool _lifts(Widget w) {
  final decoration = switch (w) {
    Container(:final decoration) => decoration,
    AnimatedContainer(:final decoration) => decoration,
    DecoratedBox(:final decoration) => decoration,
    _ => null,
  };
  return decoration is BoxDecoration &&
      (decoration.boxShadow?.isNotEmpty ?? false);
}
