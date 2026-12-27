import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

    await tester.tapAt(const Offset(0, 20));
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

  testBothThemes('titel: Archivo Black 20', (tester, dark) async {
    await pumpThemed(tester, _opener(), dark: dark);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final style = tester.widget<Text>(find.text('Titel')).style!;
    expect(style.fontFamily, 'ArchivoBlack');
    expect(style.fontSize, 20);
    expect(style.fontWeight, FontWeight.w900);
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

  testWidgets('toetsenbord open: Daan weg, cursor en keuze blijven', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    var chosen = false;
    await pumpThemed(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showAppSheet<void>(
            context: context,
            scrollable: true,
            above: const Text('Daan'),
            builder: (_) => StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  Checkbox(
                    value: chosen,
                    onChanged: (v) => setState(() => chosen = v!),
                  ),
                  const TextField(),
                ],
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
      dark: false,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Daan'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    // The keyboard comes up, as on a real device.
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    await tester.pumpAndSettle();

    expect(find.text('Daan'), findsNothing);
    expect(
      tester.state<EditableTextState>(find.byType(EditableText)),
      same(field),
    );
    expect(field.widget.focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    // Beside the field closes the keyboard (B-107): number pads have no key.
    await tester.tapAt(
      tester.getTopLeft(find.byKey(const ValueKey('app-sheet-surface'))) +
          const Offset(40, 30),
    );
    await tester.pumpAndSettle();
    expect(field.widget.focusNode.hasFocus, isFalse);

    await tester.enterText(find.byType(TextField), 'Eigen reden');
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.text('Daan'), findsOneWidget);
    expect(find.text('Eigen reden'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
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
      greaterThanOrEqualTo(StickerLift.card.depth),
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

  group('a sheet with a half-filled form', () {
    late SheetGuard guard;
    String? result;

    Future<void> open(WidgetTester tester) async {
      guard = SheetGuard()..unsaved = () => true;
      result = 'untouched';
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light('#006837'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result = await showAppSheet<String>(
                  context: context,
                  guard: guard,
                  builder: (sheet) => SizedBox(
                    height: 200,
                    child: TextButton(
                      onPressed: () => Navigator.of(sheet).pop('saved'),
                      child: const Text('Bewaar'),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    final ways = <String, Future<void> Function(WidgetTester)>{
      'swipe': (tester) => tester.fling(
        find.byKey(const ValueKey('app-sheet-grabber')),
        const Offset(0, 300),
        1500,
      ),
      'slow drag': (tester) => tester.drag(
        find.byKey(const ValueKey('app-sheet-grabber')),
        const Offset(0, 500),
      ),
      'tap beside': (tester) => tester.tapAt(const Offset(0, 20)),
      'back button': (tester) => tester.binding.handlePopRoute(),
      'tap on the grabber': (tester) =>
          tester.tap(find.byKey(const ValueKey('app-sheet-grabber'))),
      'escape key': (tester) => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      'screen reader': (tester) async => tester.semantics.tap(
        find.semantics.byPredicate(
          (node) =>
              node.label == 'Sluiten' &&
              node.getSemanticsData().flagsCollection.isButton,
        ),
      ),
    };
    for (final MapEntry(:key, value: close) in ways.entries) {
      testWidgets('asks first on a $key, and stays or goes', (tester) async {
        await open(tester);
        final top = tester.getTopLeft(find.text('Bewaar'));

        await close(tester);
        await tester.pumpAndSettle();
        expect(find.text('Wijzigingen weggooien?'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('sheet-discard-back')));
        await tester.pumpAndSettle();
        // Back where it was, also after it had already slid away.
        expect(tester.getTopLeft(find.text('Bewaar')), top);
        expect(result, 'untouched');

        await close(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sheet-discard-ok')));
        await tester.pumpAndSettle();
        expect(find.text('Bewaar'), findsNothing);
        expect(result, isNull);
      });
    }

    testWidgets('saving does not ask', (tester) async {
      await open(tester);
      await tester.tap(find.text('Bewaar'));
      await tester.pumpAndSettle();
      expect(find.text('Wijzigingen weggooien?'), findsNothing);
      expect(result, 'saved');
    });

    testWidgets('saved while the question is open: closes as saved', (
      tester,
    ) async {
      await open(tester);
      final form = tester.element(find.text('Bewaar'));
      await tester.tapAt(const Offset(0, 20));
      await tester.pumpAndSettle();
      expect(find.text('Wijzigingen weggooien?'), findsOneWidget);

      Navigator.of(form).pop('saved');
      await tester.pumpAndSettle();
      expect(find.text('Wijzigingen weggooien?'), findsNothing);
      expect(find.text('Bewaar'), findsNothing);
      expect(result, 'saved');
    });

    testWidgets('nothing filled in: it just closes', (tester) async {
      await open(tester);
      guard.unsaved = () => false;
      await tester.tapAt(const Offset(0, 20));
      await tester.pumpAndSettle();
      expect(find.text('Bewaar'), findsNothing);
      expect(result, isNull);
    });
  });
}
