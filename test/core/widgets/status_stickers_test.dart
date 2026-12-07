import 'package:assistje/core/widgets/status_stickers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

void main() {
  testBothThemes('stickertjes tekenen en dragen hun label voor VoiceOver', (
    tester,
    dark,
  ) async {
    await pumpThemed(
      tester,
      const Row(
        children: [
          StatusSticker.injured(label: 'geblesseerd'),
          StatusSticker.vacation(label: 'op vakantie'),
          StatusSticker.keeper(label: 'keeper'),
        ],
      ),
      dark: dark,
    );
    for (final label in ['geblesseerd', 'op vakantie', 'keeper']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
