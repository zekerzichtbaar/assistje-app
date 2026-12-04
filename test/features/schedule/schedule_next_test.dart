import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'schedule_fixtures.dart';

Finder _glyph(GlyphName name) =>
    find.byWidgetPredicate((w) => w is Glyph && w.name == name);

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Het event-formulier in de nieuwe stijl (`EventFormSheet.tsx`):
/// getekende iconen op de typeknoppen en bij de schakelaars, en de
/// schakelaar van het huis.
void main() {
  testWidgets('typeknoppen, toeschouwers en de schakelaar van het huis', (
    tester,
  ) async {
    final (container, _) = await pumpSignedIn(
      tester,
      design: AppDesign.next,
      teams: [ApiFixtures.membership(role: 'trainer')],
      setup: (http) => http.on(
        'GET /teams/3/schedule/options',
        200,
        ScheduleFixtures.options(),
      ),
    );
    unawaited(container.read(routerProvider).push(AppRoutes.schedule));
    await pumpUntilFound(tester, find.byKey(const ValueKey('schedule-form')));
    await tester.pumpAndSettle();

    Finder inType(String type, Finder matching) => find.descendant(
      of: find.byKey(ValueKey('schedule-type-$type')),
      matching: matching,
    );
    expect(inType('training', _glyph(GlyphName.tactics)), findsOneWidget);
    expect(inType('match', _glyph(GlyphName.trophy)), findsOneWidget);
    expect(inType('activity', _glyph(GlyphName.party)), findsOneWidget);
    expect(inType('training', find.byType(PhosphorIcon)), findsNothing);

    // Wekelijks herhalen: de schakelaar van het huis (`Toggle.tsx`).
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('schedule-recur-card')),
        matching: find.byType(StickerSwitch),
      ),
      findsOneWidget,
    );

    // Activiteit: de verrekijker bij "toeschouwers".
    await _tap(tester, 'schedule-type-activity');
    expect(find.byKey(const ValueKey('schedule-spectators')), findsOneWidget);
    expect(_glyph(GlyphName.binoculars), findsOneWidget);
  });
}
