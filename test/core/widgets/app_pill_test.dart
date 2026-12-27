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
    final idle = t.ink;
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
    expect(sticker.boxShadow!.single.offset, const Offset(0, 1));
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

  group('tab-pills over de volle breedte', () {
    Future<List<double>> widths(
      WidgetTester tester,
      double room,
      List<String> labels, {
      String? selected,
    }) async {
      await pumpThemed(
        tester,
        Center(
          child: SizedBox(
            width: room,
            child: AppTabPills<String>(
              fullWidth: true,
              tabs: [for (final l in labels) AppTabPill(value: l, label: l)],
              selected: selected ?? labels.first,
              onChanged: (_) {},
            ),
          ),
        ),
        dark: false,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Never shrunk: every label keeps the same letter height.
      expect(find.byType(FittedBox), findsNothing);
      return [
        for (final l in labels)
          tester
              .getSize(
                find
                    .ancestor(
                      of: find.text(l.toUpperCase()),
                      matching: find.byType(GestureDetector),
                    )
                    .first,
              )
              .width,
      ];
    }

    testWidgets('past het, dan zijn de tabs even breed', (tester) async {
      final w = await widths(tester, 340, ['Kort', 'Ook kort']);
      expect(w[0], moreOrLessEquals(w[1], epsilon: 0.5));
      expect(find.byType(SingleChildScrollView), findsNothing);
    });

    testWidgets('een lang woord krijgt meer ruimte', (tester) async {
      final w = await widths(tester, 380, ['Bar', 'Was', 'Kantinedienst']);
      expect(w[2], greaterThan(w[0] + 20));
      expect(find.byType(SingleChildScrollView), findsNothing);
    });

    testWidgets('past het ook dan niet, dan schuift de rij met de gekozen '
        'tab in beeld', (tester) async {
      const labels = ['Scheidsrechters', 'Kantinedienst', 'Terreindienst'];
      await widths(tester, 260, labels, selected: labels.last);
      final row = tester.getRect(find.byType(SingleChildScrollView));
      final chosen = tester.getRect(find.text('TERREINDIENST'));
      expect(chosen.right, lessThanOrEqualTo(row.right));
      expect(chosen.left, greaterThanOrEqualTo(row.left));
    });

    testWidgets('schuift de rij, dan valt de rand door een tab: zo zie je dat '
        'er meer is', (tester) async {
      const labels = ['Kantine', 'Terrein', 'Rijden', 'Ballen halen', 'Was'];
      for (final room in [300.0, 335.0, 360.0]) {
        await widths(tester, room, labels);
        final edge = tester.getRect(find.byType(SingleChildScrollView)).right;
        final cut = labels.map((l) {
          final tab = tester.getRect(
            find
                .ancestor(
                  of: find.text(l.toUpperCase()),
                  matching: find.byType(GestureDetector),
                )
                .first,
          );
          return (edge - tab.left) / tab.width;
        });
        expect(
          cut.where((f) => f >= 0.3 && f <= 0.8),
          hasLength(1),
          reason: '$room',
        );
      }
    });
  });
}
