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
}
