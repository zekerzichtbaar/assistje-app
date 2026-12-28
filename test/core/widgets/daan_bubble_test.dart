import 'package:assistje/core/widgets/daan_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

FontWeight? _weight(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!.fontWeight;

void main() {
  const short = 'Zet je eerste dienst erin.';
  const long =
      'Stuur een bericht naar het hele team. Wie meldingen aan heeft, ziet '
      'het meteen op de telefoon. De rest leest het in de app.';

  testWidgets('alleen een korte zin is vet', (tester) async {
    await pumpThemed(tester, const DaanBubble(text: short), dark: false);
    expect(short.length, lessThanOrEqualTo(DaanBubble.shortTextMax));
    expect(_weight(tester, short), FontWeight.w700);
  });

  testWidgets('een lang verhaal zonder titel is niet vet', (tester) async {
    await pumpThemed(tester, const DaanBubble(text: long), dark: false);
    expect(long.length, greaterThan(DaanBubble.shortTextMax));
    expect(_weight(tester, long), isNot(FontWeight.w700));
  });

  testWidgets('met een titel: de titel vet, de tekst gewoon', (tester) async {
    await pumpThemed(
      tester,
      const DaanBubble(title: 'Iets te melden?', text: short),
      dark: false,
    );
    expect(_weight(tester, 'Iets te melden?'), FontWeight.w700);
    expect(_weight(tester, short), isNot(FontWeight.w700));
  });
}
