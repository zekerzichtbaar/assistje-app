import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/shell/glass_tab_bar.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/glyph.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

/// De shell (`BottomNav.tsx`, `NavGlyph.tsx`, `NotificationBell.tsx`).
void main() {
  final player = ApiFixtures.membership(
    features: {'stats': true},
    hasPoule: true,
    unread: 12,
  );

  Glyph glyphOf(WidgetTester tester, String item) =>
      tester.widget<Glyph>(find.byKey(ValueKey('nav-glyph-$item')));

  testWidgets('tabbalk: effen vlak zonder glas', (tester) async {
    await pumpSignedIn(tester, teams: [player]);

    final surface = tester.widget<DecoratedBox>(
      find.byKey(const Key('nav-bar-surface')),
    );
    final decoration = surface.decoration as BoxDecoration;
    final t = AssistjeTokens.of(tester.element(find.byType(GlassTabBar)));
    expect(decoration.color, t.surface);
    expect(decoration.border, isNotNull);
    expect(
      find.descendant(
        of: find.byType(GlassTabBar),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('tab-pill')), findsOneWidget);
  });

  testWidgets('tabbalk: getekende iconen, actief in kleur, de rest stil', (
    tester,
  ) async {
    final (container, _) = await pumpSignedIn(tester, teams: [player]);
    final router = container.read(routerProvider);

    expect(glyphOf(tester, 'agenda').name, GlyphName.agenda);
    expect(glyphOf(tester, 'agenda').tone, GlyphTone.color);
    expect(glyphOf(tester, 'agenda').size, 28);
    // De bal van de sport voor Stats.
    expect(glyphOf(tester, 'stats').name, GlyphName.football);
    expect(glyphOf(tester, 'stats').tone, GlyphTone.quiet);
    expect(glyphOf(tester, 'stats').size, 26);
    expect(glyphOf(tester, 'hallOfFame').name, GlyphName.ranking);
    expect(glyphOf(tester, 'poule').name, GlyphName.poule);
    // Meer heeft geen tekening maar je eigen foto, zoals "Mij" op het web.
    expect(find.byKey(const ValueKey('nav-glyph-more')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('tab-more')),
        // Met foto het plaatje, zonder je initialen.
        matching: find.byWidgetPredicate(
          (w) =>
              w.key == const ValueKey('nav-profile-photo') ||
              w.key == const ValueKey('nav-profile-initials'),
        ),
      ),
      findsWidgets,
    );

    // Bij het openen speelt niets: dat is de begintoestand, geen wissel.
    Finder moving(String item) => find.descendant(
      of: find.byKey(ValueKey('nav-glyph-$item')),
      matching: find.byType(Transform),
    );
    expect(moving('agenda'), findsNothing);

    // Een tik op Stats: de bal stuitert (`NavGlyph`), en houdt daarna op.
    await tester.tap(find.byKey(const Key('tab-stats')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(moving('stats'), findsWidgets);
    await tester.pumpAndSettle();
    expect(moving('stats'), findsNothing);
    expect(router.state.uri.path, '/stats');
    expect(glyphOf(tester, 'stats').tone, GlyphTone.color);
    expect(glyphOf(tester, 'agenda').tone, GlyphTone.quiet);
  });

  testWidgets('bel: getekend, sticker met koraal badge en 9+', (tester) async {
    await pumpSignedIn(tester, teams: [player]);

    expect(find.byKey(const Key('shell-bell-glyph')), findsOneWidget);
    final badge = find.byKey(const Key('shell-bell-badge'));
    expect(
      find.descendant(of: badge, matching: find.text('9+')),
      findsOneWidget,
    );
    final box =
        tester
                .widget<Container>(
                  find.descendant(of: badge, matching: find.byType(Container)),
                )
                .decoration!
            as BoxDecoration;
    expect(box.color, AssistjeDesign.badge);
    // De bel zelf is een icoonknop van 44 (`.ib`).
    expect(
      tester.getSize(find.byKey(const Key('shell-bell'))),
      const Size(44, 44),
    );
  });

  testWidgets('de knoppen bovenin staan recht boven de titel en de inhoud', (
    tester,
  ) async {
    await pumpSignedIn(tester, teams: [player]);
    final home = tester.getRect(find.byKey(const Key('shell-home')));
    final bell = tester.getRect(find.byKey(const Key('shell-bell')));
    final width = tester.getSize(find.byType(MaterialApp)).width;
    expect(home.left, 18);
    expect(width - bell.right, 18);

    await tester.tap(find.byKey(const Key('tab-stats')));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(const Key('placeholder-title')).last).left,
      home.left,
    );
  });
}
