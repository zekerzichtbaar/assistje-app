import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light('#006837'),
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('bekende sleutel: de tekening uit TITLE_GLYPH', (tester) async {
    await _pump(tester, const TitleIcon(titleKey: 'topscorer', emoji: '👑'));

    final glyph = tester.widget<Glyph>(find.byType(Glyph));
    expect(glyph.name, GlyphName.crown);
    expect(glyph.tone, GlyphTone.color);
    expect(find.text('👑'), findsNothing);
  });

  testWidgets('nog niemand: de stille variant', (tester) async {
    await _pump(tester, const TitleIcon(titleKey: 'slager', muted: true));

    final glyph = tester.widget<Glyph>(find.byType(Glyph));
    expect(glyph.name, GlyphName.card);
    expect(glyph.tone, GlyphTone.quiet);
  });

  testWidgets('onbekende sleutel: terug naar de emoji', (tester) async {
    await _pump(tester, const TitleIcon(titleKey: 'nieuw', emoji: '🦄'));

    expect(find.byType(Glyph), findsNothing);
    expect(find.text('🦄'), findsOneWidget);
  });

  testWidgets('de Bankzitter is Daan, grijs zolang niemand hem heeft', (
    tester,
  ) async {
    await _pump(tester, const TitleIcon(titleKey: 'bankzitter', emoji: '🪑'));
    expect(find.byKey(const ValueKey('title-presenter')), findsOneWidget);
    expect(find.byType(PresenterFace), findsOneWidget);
    expect(find.byType(ColorFiltered), findsNothing);

    await _pump(
      tester,
      const TitleIcon(titleKey: 'bankzitter', emoji: '🪑', muted: true),
    );
    expect(find.byType(ColorFiltered), findsOneWidget);
  });

  testWidgets('Sven van Beek-bokaal: de bal in eigen net', (tester) async {
    await _pump(tester, const TitleIcon(titleKey: 'sven_van_beek'));
    expect(find.byKey(const ValueKey('title-own-goal')), findsOneWidget);
    expect(tester.widget<OwnGoalIcon>(find.byType(OwnGoalIcon)).muted, isFalse);

    await _pump(
      tester,
      const TitleIcon(titleKey: 'sven_van_beek', muted: true),
    );
    expect(tester.widget<OwnGoalIcon>(find.byType(OwnGoalIcon)).muted, isTrue);
  });
}
