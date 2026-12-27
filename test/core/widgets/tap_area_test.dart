import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child, {double scale = 1}) => MaterialApp(
    theme: AppTheme.light('#006837'),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Scaffold(body: child),
    ),
  );

  testWidgets('losse toetsenbordtoetsen: Tab komt op de knop, spatie drukt', (
    tester,
  ) async {
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    var saved = 0;
    await tester.pumpWidget(
      host(
        Column(
          children: [
            const PrimaryButton(label: 'Uit', onPressed: null),
            PrimaryButton(label: 'Opslaan', onPressed: () => saved++),
          ],
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final ring = find.descendant(
      of: find.widgetWithText(TapArea, 'Opslaan'),
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.foregroundPainter != null,
      ),
    );
    expect(ring, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(saved, 1);
  });

  testWidgets('aanraken: "volgende" slaat een knop tussen twee velden over', (
    tester,
  ) async {
    final second = FocusNode();
    addTearDown(second.dispose);
    await tester.pumpWidget(
      host(
        Column(
          children: [
            const TextField(
              key: ValueKey('one'),
              textInputAction: TextInputAction.next,
            ),
            PrimaryButton(label: 'Toon', onPressed: () {}),
            TextField(focusNode: second),
          ],
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('one')));
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(second.hasFocus, isTrue);
  });

  testWidgets('grote tekst: een naam en een knop vallen niet weg', (
    tester,
  ) async {
    late int normal, large;
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) {
            normal = fitLines(context);
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) {
            large = fitLines(context);
            return SizedBox(
              width: 140,
              child: PrimaryButton(
                label: 'Wedstrijd beëindigen',
                onPressed: () {},
              ),
            );
          },
        ),
        scale: 2,
      ),
    );
    expect(normal, 1);
    expect(large, greaterThan(5));
    expect(tester.getSize(find.byType(PrimaryButton)).height, greaterThan(60));
    expect(tester.takeException(), isNull);
  });
}
