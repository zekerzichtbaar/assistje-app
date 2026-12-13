import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/team/board_test_helpers.dart' show loadBoardFonts;
import 'widget_harness.dart';

void main() {
  // Echte letters: de initialen mogen bij gewone tekst niet krimpen.
  setUpAll(loadBoardFonts);

  test('initialen zoals Avatar.tsx', () {
    expect(AppAvatar.initialsOf('jan de vries'), 'JD');
    expect(AppAvatar.initialsOf('  Piet  '), 'P');
    expect(AppAvatar.initialsOf(''), '?');
    expect(AppAvatar.initialsOf('Émile Zola Extra'), 'ÉZ');
  });

  testBothThemes('zonder foto: initialen', (tester, dark) async {
    await pumpThemed(
      tester,
      const Center(child: AppAvatar(name: 'Sanne Bakker')),
      dark: dark,
    );
    expect(find.text('SB'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testBothThemes('foto faalt: initialen blijven staan', (tester, dark) async {
    // In tests geeft elke netwerkfoto een 400 → errorBuilder.
    await pumpThemed(
      tester,
      const Center(
        child: AppAvatar(
          name: 'Sanne Bakker',
          imageUrl: 'https://example.test/a.jpg',
          size: 56,
        ),
      ),
      dark: dark,
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('SB'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testBothThemes('statusstip en ring', (tester, dark) async {
    await pumpThemed(
      tester,
      const Center(
        child: AppAvatar(
          name: 'Kees',
          ring: Colors.green,
          statusColor: StatusColors.present,
        ),
      ),
      dark: dark,
    );
    final dot = tester.widget<Container>(
      find.byKey(const ValueKey('app-avatar-status')),
    );
    expect((dot.decoration! as BoxDecoration).color, StatusColors.present);
    expect(find.text('K'), findsOneWidget);
  });

  // Hoe groot de initialen op het scherm staan, na een eventuele krimp.
  Size shown(WidgetTester tester, String initials) =>
      tester.getRect(find.text(initials)).size;

  for (final size in [24.0, 32.0, 36.0, 40.0, 56.0, 80.0]) {
    testBothThemes('gewone tekst op $size: initialen krimpen niet', (
      tester,
      dark,
    ) async {
      await pumpThemed(
        tester,
        Center(
          child: AppAvatar(name: 'Willem Mulder', size: size),
        ),
        dark: dark,
      );
      final box = tester.renderObject<RenderBox>(find.text('WM'));
      expect(shown(tester, 'WM').width, moreOrLessEquals(box.size.width));
    });
  }

  testBothThemes('AX5: initialen blijven in licht binnen het rondje', (
    tester,
    dark,
  ) async {
    await pumpThemed(
      tester,
      MediaQuery.withClampedTextScaling(
        minScaleFactor: 3.12,
        maxScaleFactor: 3.12,
        child: const Center(child: AppAvatar(name: 'Willem Mulder', size: 32)),
      ),
      dark: dark,
    );
    // Donker blijft zoals het was.
    expect(
      find.descendant(
        of: find.byType(AppAvatar),
        matching: find.byType(FittedBox),
      ),
      dark ? findsNothing : findsOneWidget,
    );
    if (dark) return;
    final circle = tester.getRect(find.byType(AppAvatar));
    final text = tester.getRect(find.text('WM'));
    expect(text.width, lessThan(circle.width));
    expect(text.height, lessThanOrEqualTo(circle.height));
    expect(text.center.dx, moreOrLessEquals(circle.center.dx));
    expect(text.center.dy, moreOrLessEquals(circle.center.dy));
  });
}
