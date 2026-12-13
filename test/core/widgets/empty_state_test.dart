import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'widget_harness.dart';

void main() {
  testBothThemes('icoon, titel, tekst en actie', (tester, dark) async {
    var taps = 0;
    await pumpThemed(
      tester,
      Center(
        child: EmptyState(
          icon: PhosphorIconsDuotone.calendarBlank,
          title: 'Geen events',
          description: 'Er staat nog niets gepland.',
          action: PrimaryButton(label: 'Toevoegen', onPressed: () => taps++),
        ),
      ),
      dark: dark,
    );
    if (dark) {
      // Donker: de kalender heeft een tekening, die staat er in plaats van
      // het icoon.
      expect(
        tester
            .widget<Glyph>(find.byKey(const ValueKey('empty-state-glyph')))
            .name,
        GlyphName.agenda,
      );
      expect(find.byType(PhosphorIcon), findsNothing);
    } else {
      // Licht: Daan zegt het, geen systeemicoon.
      expect(find.byKey(const ValueKey('empty-state-daan')), findsOneWidget);
      expect(find.byType(Glyph), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('daan-bubble')),
          matching: find.text('Er staat nog niets gepland.'),
        ),
        findsOneWidget,
      );
    }
    expect(find.text('Geen events'), findsOneWidget);
    expect(find.text('Er staat nog niets gepland.'), findsOneWidget);
    await tester.tap(find.text('Toevoegen'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testBothThemes('zonder tekst en actie', (tester, dark) async {
    await pumpThemed(
      tester,
      const Center(
        child: EmptyState(
          icon: PhosphorIconsDuotone.usersThree,
          title: 'Nog geen spelers',
        ),
      ),
      dark: dark,
    );
    expect(find.text('Nog geen spelers'), findsOneWidget);
    expect(find.byType(PrimaryButton), findsNothing);
  });
}
