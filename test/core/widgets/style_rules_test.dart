import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/profile/presentation/widgets/settings_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rules every screen leans on, light and dark, in the shared parts.
void main() {
  double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
  }

  Future<void> pump(WidgetTester tester, Widget child, {bool dark = true}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.dark(null) : AppTheme.light(null),
          home: Scaffold(body: Center(child: child)),
        ),
      );

  testWidgets('dashed line: the token of the theme', (tester) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, const StickerDivider(), dark: dark);
      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(StickerDivider),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(
        (paint.painter! as DashedLinePainter).color,
        AssistjeDesign(dark: dark).dashes,
      );
    }
  });

  testWidgets('empty check box in the dark: 3:1 on a card and on a panel', (
    tester,
  ) async {
    await pump(tester, const StickerCheckBox(value: false));
    final box = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(StickerCheckBox),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final edge = ((box.decoration! as BoxDecoration).border! as Border).top;
    final t = AssistjeTokens.of(tester.element(find.byType(StickerCheckBox)));
    for (final under in [t.surface, t.raised]) {
      expect(
        contrast(Color.alphaBlend(edge.color, under), under),
        greaterThanOrEqualTo(3),
      );
    }
  });

  testWidgets('loose lines in a drawing get a light edge, only in the dark', (
    tester,
  ) async {
    Object svg() =>
        tester.widget<SvgPicture>(find.byType(SvgPicture)).bytesLoader;
    for (final name in [GlyphName.goal, GlyphName.coffee, GlyphName.flag]) {
      await pump(tester, Glyph(name), dark: false);
      final light = svg();
      await tester.pumpWidget(const SizedBox());
      await pump(tester, Glyph(name));
      expect(svg(), isNot(light), reason: name.name);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a settings group is a card: no shadow', (tester) async {
    await pump(tester, const SettingsGroup(children: [Text('x')]), dark: false);
    final shadows = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(SettingsGroup),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((b) => b.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.boxShadow?.isNotEmpty ?? false);
    expect(shadows, isEmpty);
  });

  testWidgets('a list of choices is one card with the chosen row in yellow', (
    tester,
  ) async {
    await pump(
      tester,
      AppOptionPicker<int>(
        icon: Icons.abc,
        buttonLabel: 'Twee',
        sheetTitle: 'Kies',
        selected: 2,
        onSelected: (_) {},
        options: const [
          AppPickerOption(value: 1, label: 'Een', key: Key('1'), section: 'A'),
          AppPickerOption(value: 2, label: 'Twee', key: Key('2'), section: 'A'),
          AppPickerOption(value: 3, label: 'Drie', key: Key('3'), section: 'B'),
        ],
      ),
      dark: false,
    );
    await tester.tap(find.byType(AppOptionPicker<int>));
    await tester.pumpAndSettle();
    expect(find.byType(OptionCard), findsNWidgets(2));
    Color? fill(String key) => tester
        .widget<Material>(
          find
              .descendant(
                of: find.byKey(Key(key)),
                matching: find.byType(Material),
              )
              .first,
        )
        .color;
    expect(fill('2'), AssistjeDesign.sun);
    expect(fill('1'), Colors.transparent);
  });

  testWidgets('a confirmation with an explanation: the question is the title', (
    tester,
  ) async {
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showConfirmDialog(
            context,
            message: 'Periode sluiten? Daarna begint iedereen op nul.',
            confirmLabel: 'Ja',
            cancelLabel: 'Nee',
          ),
          child: const Text('open'),
        ),
      ),
      dark: false,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Periode sluiten?'), findsOneWidget);
    expect(find.text('Daarna begint iedereen op nul.'), findsOneWidget);
  });
}
