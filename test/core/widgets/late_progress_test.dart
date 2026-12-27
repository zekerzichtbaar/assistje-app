import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

void main() {
  testWidgets('only shows when loading takes long, and never moves the rest', (
    tester,
  ) async {
    Future<void> show(bool active) => pumpThemed(
      tester,
      Column(
        children: [
          LateProgress(active: active),
          const Text('Lijst'),
        ],
      ),
      dark: false,
    );
    final bar = find.byType(LinearProgressIndicator);

    await show(false);
    final top = tester.getTopLeft(find.text('Lijst')).dy;

    await show(true);
    await tester.pump(const Duration(milliseconds: 900));
    expect(bar, findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(bar, findsOneWidget);
    expect(tester.getTopLeft(find.text('Lijst')).dy, top);

    await show(false);
    expect(bar, findsNothing);
    expect(tester.getTopLeft(find.text('Lijst')).dy, top);
  });
}
