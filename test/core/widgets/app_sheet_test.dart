import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

Widget _opener({bool scrollable = false}) => Builder(
  builder: (context) => Center(
    child: TextButton(
      onPressed: () => showAppSheet<void>(
        context: context,
        title: 'Titel',
        scrollable: scrollable,
        actions: [const Text('Actie')],
        builder: (_) => const SizedBox(height: 120, child: Text('Inhoud')),
      ),
      child: const Text('open'),
    ),
  ),
);

void main() {
  testBothThemes('sheet toont greep, titel, acties en inhoud', (
    tester,
    dark,
  ) async {
    await pumpThemed(tester, _opener(), dark: dark);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app-sheet-grabber')), findsOneWidget);
    expect(find.text('Titel'), findsOneWidget);
    expect(find.text('Actie'), findsOneWidget);
    expect(find.text('Inhoud'), findsOneWidget);
  });

  testBothThemes('omlaag slepen sluit de sheet', (tester, dark) async {
    await pumpThemed(tester, _opener(), dark: dark);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const ValueKey('app-sheet-grabber')),
      const Offset(0, 500),
    );
    await tester.pumpAndSettle();
    expect(find.text('Inhoud'), findsNothing);
  });

  testBothThemes('tik op de backdrop sluit de sheet', (tester, dark) async {
    await pumpThemed(tester, _opener(scrollable: true), dark: dark);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Inhoud'), findsNothing);
  });

  testWidgets('sheet blijft binnen 88% van de schermhoogte', (tester) async {
    await pumpThemed(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showAppSheet<void>(
            context: context,
            scrollable: true,
            builder: (_) => const SizedBox(height: 3000),
          ),
          child: const Text('open'),
        ),
      ),
      dark: false,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final size = tester.getSize(find.byType(AppSheet));
    expect(size.height, lessThanOrEqualTo(screen.height * 0.88 + 0.01));
    expect(tester.takeException(), isNull);
  });

  testBothThemes('titel: Archivo Black 20, donker de titel van altijd', (
    tester,
    dark,
  ) async {
    await pumpThemed(tester, _opener(), dark: dark);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final style = tester.widget<Text>(find.text('Titel')).style!;
    expect(style.fontFamily, dark ? isNull : 'ArchivoBlack');
    expect(style.fontSize, dark ? 16 : 20);
    expect(style.fontWeight, dark ? FontWeight.w600 : FontWeight.w900);
  });

  testBothThemes('lange titel met actie past op 320 bij grote tekst', (
    tester,
    dark,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      MediaQuery.withClampedTextScaling(
        minScaleFactor: 2,
        maxScaleFactor: 2,
        child: AppSheet(
          title: 'Wedstrijdverslag overnemen',
          scrollable: true,
          actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.add))],
          child: const SizedBox(height: 900),
        ),
      ),
      dark: dark,
    );
    expect(tester.takeException(), isNull);
  });

  testBothThemes('scrollende sheet: zijschaduw binnen het scrollvlak, de '
      'inhoud blijft op zijn plek en onder de titel', (tester, dark) async {
    Future<Rect> content({required bool scrollable}) async {
      await pumpThemed(
        tester,
        Align(
          alignment: Alignment.bottomCenter,
          child: AppSheet(
            title: 'Titel',
            scrollable: scrollable,
            child: SizedBox(
              key: const ValueKey('inhoud'),
              height: scrollable ? 2000 : 100,
            ),
          ),
        ),
        dark: dark,
      );
      return tester.getRect(find.byKey(const ValueKey('inhoud')));
    }

    final plain = await content(scrollable: false);
    final inner = await content(scrollable: true);
    expect(inner.left, plain.left);
    expect(inner.right, plain.right);

    final scroll = find.byType(SingleChildScrollView);
    final view = tester.getRect(scroll);
    expect(
      view.right - inner.right,
      dark ? 0 : greaterThanOrEqualTo(StickerLift.card.depth),
    );
    // Nog steeds geknipt, dus niets scrolt over de greep of de titel.
    expect(
      tester.widget<SingleChildScrollView>(scroll).clipBehavior,
      Clip.hardEdge,
    );
    final title = tester.getRect(find.text('Titel'));
    expect(title.left, inner.left);
    expect(view.top, greaterThanOrEqualTo(title.bottom));
  });
}
