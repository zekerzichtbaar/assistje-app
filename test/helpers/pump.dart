import 'package:flutter_test/flutter_test.dart';

/// Pompt frames tot [finder] iets vindt (spinners maken `pumpAndSettle`
/// onbruikbaar zolang er geladen wordt), en laat daarna alles uitlopen.
/// Gebruik het dus niet voor een scherm met een blijvende spinner.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxFrames = 100,
}) async {
  for (var i = 0; i < maxFrames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) {
      // Laat de routeovergang uitlopen, zodat taps het nieuwe scherm raken.
      await tester.pumpAndSettle();
      return;
    }
  }
  throw TestFailure('Niet gevonden na $maxFrames frames: $finder');
}

/// Pompt frames tot [condition] waar is (bv. een provider die na een
/// netwerkantwoord verandert), en laat daarna alles uitlopen.
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxFrames = 100,
}) async {
  for (var i = 0; i < maxFrames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (condition()) {
      await tester.pumpAndSettle();
      return;
    }
  }
  throw TestFailure('Voorwaarde niet gehaald na $maxFrames frames');
}

/// Closes the open sheet the way a user does: by tapping above it. Forms have
/// no "Annuleren" button.
Future<void> closeSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(10, 10));
  await tester.pumpAndSettle();
}
