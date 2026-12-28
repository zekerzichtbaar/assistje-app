import 'package:assistje/core/shell/nav_items.dart';
import 'package:assistje/core/shell/nav_presentation.dart';
import 'package:assistje/core/widgets/glyph.dart';
import 'package:assistje/core/widgets/sticker_chevron.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

/// Eén plaatje per betekenis (R7) en één pijltje (R6) in het menu.
void main() {
  test('Diensten is overal de bezem; de vlag is alleen voor vlaggen', () {
    for (final item in [NavItem.duties, NavItem.dutyOverview]) {
      expect(navGlyph(item), GlyphName.broom, reason: '$item');
      expect(navIcon(item, active: true), PhosphorIconsFill.broom);
      expect(navIcon(item, active: false), PhosphorIconsDuotone.broom);
    }
    for (final item in NavItem.values) {
      expect(navGlyph(item), isNot(GlyphName.flag), reason: '$item');
    }
  });

  testWidgets('de rijen in Meer hebben het gedeelde pijltje, geen eigen', (
    tester,
  ) async {
    await pumpSignedIn(
      tester,
      teams: [
        ApiFixtures.membership(
          role: 'trainer',
          abilities: ['lineup', 'training_points', 'fines'],
          features: {'fines': true},
        ),
      ],
    );
    await openMenu(tester);

    final row = find.byKey(const ValueKey('menu-duties'));
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.byType(StickerChevron)),
      findsOneWidget,
    );
    // Het nagemaakte grijze pijltje van 16 is weg.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is PhosphorIcon &&
            w.icon == PhosphorIconsBold.caretRight &&
            w.size == 16,
      ),
      findsNothing,
    );
  });
}
