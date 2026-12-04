import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/widgets/glyph.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('elke tekening rendert, in kleur en gedempt', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light('#006837'),
        home: Wrap(
          children: [
            for (final name in GlyphName.values) ...[
              Glyph(name),
              Glyph(name, size: 18, tone: GlyphTone.quiet),
            ],
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SvgPicture), findsNWidgets(GlyphName.values.length * 2));
    expect(tester.takeException(), isNull);
  });

  test('sportbal en naam uit het web', () {
    expect(sportGlyph('hockey'), GlyphName.hockey);
    expect(sportGlyph('tennis'), isNull);
    expect(glyphByName('calendarPlus'), GlyphName.calendarPlus);
    expect(glyphByName('onbekend'), isNull);
  });

  group('bewegingsjes (playing)', () {
    Future<void> pump(WidgetTester tester, Widget glyph) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light('#006837'),
        home: Center(child: glyph),
      ),
    );

    test('de tabbalk-tekeningen bewegen, de rest niet', () {
      expect(GlyphName.values.where(Glyph.canMove).toSet(), {
        GlyphName.agenda,
        GlyphName.ranking,
        GlyphName.poule,
        GlyphName.football,
        GlyphName.hockey,
        GlyphName.volleyball,
        GlyphName.korfball,
      });
    });

    for (final name in GlyphName.values.where(Glyph.canMove)) {
      testWidgets('${name.name}: speelt in lagen en eindigt als tekening', (
        tester,
      ) async {
        await pump(tester, Glyph(name, size: 28, playing: true));
        await tester.pump(const Duration(milliseconds: 120));

        // Midden in de beweging: minstens één onderdeel om zijn draaipunt.
        expect(
          find.descendant(
            of: find.byType(Glyph),
            matching: find.byType(Transform),
          ),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpAndSettle();
        expect(find.byType(SvgPicture), findsOneWidget);
      });
    }

    testWidgets('stil zonder playing, in de stille toon of met minder '
        'beweging', (tester) async {
      await pump(tester, const Glyph(GlyphName.football));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byType(SvgPicture), findsOneWidget);

      await pump(
        tester,
        const Glyph(GlyphName.ranking, tone: GlyphTone.quiet, playing: true),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byType(SvgPicture), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light('#006837'),
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Center(child: Glyph(GlyphName.agenda, playing: true)),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byType(SvgPicture), findsOneWidget);
    });
  });
}
