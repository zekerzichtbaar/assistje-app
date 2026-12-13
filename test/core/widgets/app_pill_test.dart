import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

void main() {
  testBothThemes('pill: geselecteerd in teamkleur, anders sunken', (
    tester,
    dark,
  ) async {
    var taps = 0;
    await pumpThemed(
      tester,
      Row(
        children: [
          AppPill(label: 'Aan', selected: true, onTap: () => taps++),
          const AppPill(label: 'Uit'),
        ],
      ),
      dark: dark,
    );
    final t = AssistjeTokens.of(tester.element(find.text('Aan')));
    expect(
      tester.widget<Text>(find.text('Aan')).style!.color,
      t.primaryContrast,
    );
    expect(tester.widget<Text>(find.text('Uit')).style!.color, t.inkSoft);
    await tester.tap(find.text('Aan'));
    expect(taps, 1);
  });

  testBothThemes('tab-pills: actieve tab gemarkeerd, wisselen', (
    tester,
    dark,
  ) async {
    var selected = 'a';
    await pumpThemed(
      tester,
      StatefulBuilder(
        builder: (context, setState) => AppTabPills<String>(
          tabs: const [
            AppTabPill(value: 'a', label: 'Komend'),
            AppTabPill(value: 'b', label: 'Geweest'),
          ],
          selected: selected,
          onChanged: (v) => setState(() => selected = v),
        ),
      ),
      dark: dark,
    );
    // Labels in hoofdletters. Licht: inkt op de gele sticker en inkt
    // ernaast; donker: de contrastletter op de clubkleur.
    final t = AssistjeTokens.of(tester.element(find.text('KOMEND')));
    final active = t.primaryContrast;
    final idle = dark ? t.inkSoft : AssistjeDesign.ink;
    expect(tester.widget<Text>(find.text('KOMEND')).style!.color, active);
    await tester.tap(find.text('GEWEEST'));
    await tester.pumpAndSettle();
    expect(selected, 'b');
    expect(tester.widget<Text>(find.text('GEWEEST')).style!.color, active);
    expect(tester.widget<Text>(find.text('KOMEND')).style!.color, idle);
  });

  testWidgets('segmenten (licht): witte plank met inkrand, actieve optie een '
      'gele sticker van 40 hoog', (tester) async {
    await pumpThemed(
      tester,
      Column(
        children: [
          AppTabPills<String>(
            fullWidth: true,
            tabs: const [
              AppTabPill(value: 'a', label: 'Komend'),
              AppTabPill(value: 'b', label: 'Geweest'),
            ],
            selected: 'a',
            onChanged: (_) {},
          ),
        ],
      ),
      dark: false,
    );
    await tester.pumpAndSettle();

    final plank =
        tester
                .widget<Container>(
                  find
                      .descendant(
                        of: find.byType(AppTabPills<String>),
                        matching: find.byType(Container),
                      )
                      .first,
                )
                .decoration!
            as BoxDecoration;
    expect(plank.color, Colors.white);
    expect(plank.border!.top.color, AssistjeDesign.ink);
    expect(plank.border!.top.width, AssistjeDesign.stickerBorder);
    expect(plank.borderRadius, BorderRadius.circular(16));

    final indicator = find.byKey(const ValueKey('pills-indicator'));
    final sticker =
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: indicator,
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;
    final t = AssistjeTokens.of(tester.element(indicator));
    expect(sticker.color, t.primary);
    expect(sticker.border!.top.color, AssistjeDesign.ink);
    expect(sticker.boxShadow!.single.offset, const Offset(2, 2));
    expect(sticker.borderRadius, BorderRadius.circular(11));
    expect(tester.getSize(indicator).height, 40);
  });

  testWidgets('tab-pills: de actieve pil glijdt naar de nieuwe tab', (
    tester,
  ) async {
    var selected = 'a';
    await pumpThemed(
      tester,
      StatefulBuilder(
        builder: (context, setState) => AppTabPills<String>(
          fullWidth: true,
          tabs: const [
            AppTabPill(value: 'a', label: 'Komend'),
            AppTabPill(value: 'b', label: 'Geweest'),
            AppTabPill(value: 'c', label: 'Taken'),
          ],
          selected: selected,
          onChanged: (v) => setState(() => selected = v),
        ),
      ),
      dark: false,
    );
    await tester.pump();
    final indicator = find.byKey(const ValueKey('pills-indicator'));
    double left() => tester.getTopLeft(indicator).dx;
    final start = left();

    await tester.tap(find.text('TAKEN'));
    // Eén frame om de nieuwe tab te meten, dan glijdt de pil.
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final halfway = left();
    await tester.pumpAndSettle();
    final end = left();

    expect(halfway, greaterThan(start));
    expect(halfway, lessThan(end));
    expect(
      tester.getCenter(indicator).dx,
      moreOrLessEquals(tester.getCenter(find.text('TAKEN')).dx, epsilon: 1),
    );
  });
}
