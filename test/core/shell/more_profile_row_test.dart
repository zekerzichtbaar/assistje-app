import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

/// Meer, de rij met je naam (scherm 11): onder je naam staat wat je er
/// vaker zoekt dan je naam, en niet meer je e-mailadres.
void main() {
  Future<void> openMore(WidgetTester tester, Map<String, dynamic> team) async {
    await pumpSignedIn(tester, teams: [team]);
    await tester.tap(find.byKey(const Key('tab-more')));
    await tester.pumpAndSettle();
  }

  Finder inRow(String text) => find.descendant(
    of: find.byKey(const ValueKey('menu-profile')),
    matching: find.text(text),
  );

  testWidgets('speler met vakantie en blessure: beide genoemd, geen e-mail', (
    tester,
  ) async {
    await openMore(
      tester,
      ApiFixtures.membership(features: {'vacations': true, 'injuries': true}),
    );
    expect(inRow('Sam de Vries'), findsOneWidget);
    expect(inRow('Profiel, vakantie en blessure'), findsOneWidget);
    expect(find.textContaining('sam@'), findsNothing);
    expect(
      find.bySemanticsLabel('Sam de Vries, Profiel, vakantie en blessure'),
      findsOneWidget,
    );
  });

  testWidgets('alleen wat voor jou aanstaat', (tester) async {
    await openMore(
      tester,
      ApiFixtures.membership(features: {'vacations': true}),
    );
    expect(inRow('Profiel en vakantie'), findsOneWidget);
  });

  testWidgets('trainer zonder speler: geen blessure', (tester) async {
    await openMore(
      tester,
      ApiFixtures.membership(role: 'trainer', features: {'injuries': true}),
    );
    expect(inRow('Profiel'), findsOneWidget);
  });

  testWidgets('speler met alleen blessure', (tester) async {
    await openMore(
      tester,
      ApiFixtures.membership(features: {'injuries': true}),
    );
    expect(inRow('Profiel en blessure'), findsOneWidget);
  });
}
