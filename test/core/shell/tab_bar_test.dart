import 'package:assistje/core/shell/glass_tab_bar.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

/// De tabbalk is in licht een sticker (inkrand, harde schaduw), maar houdt
/// binnenin zijn eigen grijzen (`tabBarTokens`) in plaats van de crème tokens
/// van de rest van de app. In donker volgt hij gewoon de tokens, zonder
/// schaduw. Deze test pint dat vast, ook wat er echt getekend wordt.
void main() {
  final player = ApiFixtures.membership(
    features: {'stats': true},
    hasPoule: true,
  );

  BuildContext barContext(WidgetTester tester) =>
      tester.element(find.byType(GlassTabBar));

  BoxDecoration surfaceOf(WidgetTester tester) =>
      tester
              .widget<DecoratedBox>(find.byKey(const Key('nav-bar-surface')))
              .decoration
          as BoxDecoration;

  BoxDecoration pillOf(WidgetTester tester) =>
      tester
              .widget<DecoratedBox>(
                find.descendant(
                  of: find.byKey(const Key('tab-pill')),
                  matching: find.byType(DecoratedBox),
                ),
              )
              .decoration
          as BoxDecoration;

  Color? labelColor(WidgetTester tester, String item, String label) => tester
      .widget<Text>(
        find.descendant(
          of: find.byKey(ValueKey('tab-$item')),
          matching: find.text(label),
        ),
      )
      .style
      ?.color;

  /// De kleuren die de tabbalk uit zijn tokens haalt.
  List<Color> colorsOf(AssistjeTokens t) => [
    t.primary,
    t.surface,
    t.sunken,
    t.raised,
    t.ink,
    t.inkSoft,
    t.muted,
    t.line,
    t.control,
  ];

  const surface = Color(0xFFFFFFFF);
  const sunken = Color(0xFFF3F4F6);
  const raised = Color(0xFFF9FAFB);
  const ink = Color(0xFF111827);
  const inkSoft = Color(0xFF374151);
  const muted = Color(0xFF646B78);
  const line = Color(0xFFE5E7EB);
  const control = Color(0xFFFFFFFF);

  testWidgets('licht: een sticker, met binnenin de oude grijzen', (
    tester,
  ) async {
    await pumpSignedIn(tester, teams: [player]);
    final context = barContext(tester);
    expect(Theme.of(context).brightness, Brightness.light);

    final bar = tabBarTokens(context);
    expect(bar.surface, surface);
    expect(bar.sunken, sunken);
    expect(bar.raised, raised);
    expect(bar.ink, ink);
    expect(bar.inkSoft, inkSoft);
    expect(bar.muted, muted);
    expect(bar.line, line);
    expect(bar.control, control);
    // De clubkleur blijft wel die van de app.
    final t = AssistjeTokens.of(context);
    expect(bar.primary, t.primary);
    // En de crème grond en inkt van de app zijn het juist niet.
    expect(t.sunken, isNot(sunken));
    expect(t.ink, isNot(ink));

    // De balk: wit met inkrand en de harde schaduw van een kaart.
    final face = surfaceOf(tester);
    expect(face.color, surface);
    final side = (face.border! as Border).top;
    expect(side.color, AssistjeDesign.ink);
    expect(side.width, AssistjeDesign.stickerBorder);
    expect(face.boxShadow, const [
      BoxShadow(color: AssistjeDesign.ink, offset: Offset(4, 4)),
    ]);
    // De pil onder de actieve tab: grijs vlak zonder rand.
    final pill = pillOf(tester);
    expect(pill.color, sunken);
    expect(pill.border, isNull);
    // Labels: actief in de clubkleur, de rest in het oude grijs.
    expect(labelColor(tester, 'agenda', 'Agenda'), t.primary);
    expect(labelColor(tester, 'stats', 'Stats'), muted);
  });

  testWidgets('donker: de tokens van de app', (tester) async {
    final (container, _) = await pumpSignedIn(tester, teams: [player]);
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
    await tester.pumpAndSettle();
    final context = barContext(tester);
    expect(Theme.of(context).brightness, Brightness.dark);

    final t = AssistjeTokens.of(context);
    expect(colorsOf(tabBarTokens(context)), colorsOf(t));

    final face = surfaceOf(tester);
    expect(face.color, t.surface);
    expect((face.border! as Border).top.color, t.line);
    expect(face.boxShadow, isEmpty);
    final pill = pillOf(tester);
    expect(pill.color, t.raised);
    expect((pill.border! as Border).top.color, t.line);
    expect(labelColor(tester, 'stats', 'Stats'), t.muted);
  });
}
