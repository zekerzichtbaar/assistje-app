import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/agenda/presentation/widgets/duty_icons.dart';
import 'package:assistje/features/profile/presentation/widgets/settings_group.dart';
import 'package:assistje/features/settings/presentation/widgets/duty_glyphs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'settings_fixtures.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _open(WidgetTester tester, {String? logoUrl}) async {
  final (container, _) = await pumpSignedIn(
    tester,
    teams: [SettingsFixtures.trainerMembership()],
    setup: (http) => http.on(
      'GET /teams/3/settings',
      200,
      SettingsFixtures.response(
        SettingsFixtures.settings(
          team: SettingsFixtures.team(logoUrl: logoUrl),
        ),
      ),
    ),
  );
  container.read(routerProvider).go(AppRoutes.settings);
  await pumpUntilFound(tester, _key('settings-sections'));
  await tester.pumpAndSettle();
  await _tap(tester, _key('settings-row-team'));
  await pumpUntilFound(tester, _key('settings-team-card'));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  test('diensticonen: elke sleutel uit de kiezer heeft een tekening', () {
    expect(dutyGlyphFor('BeerStein'), GlyphName.beer);
    expect(dutyGlyphFor('Fries'), GlyphName.fries);
    expect(dutyGlyphFor('t-shirt'), GlyphName.shirt);
    expect(dutyGlyphFor('🍺'), GlyphName.fries);
    expect(dutyGlyphFor(null, 'canteen'), GlyphName.beer);
    expect(dutyGlyphFor('Onbekend'), GlyphName.clipboard);
    expect(dutyGlyphFor(null), GlyphName.clipboard);
    // Alleen ClipboardText zelf is het klembord.
    for (final key in dutyIconKeys) {
      if (key == 'ClipboardText') continue;
      expect(dutyGlyphFor(key), isNot(GlyphName.clipboard), reason: key);
    }
  });

  testWidgets('logo: uploaden en verwijderen als stickerknoppen', (
    tester,
  ) async {
    await _open(tester, logoUrl: 'https://assistje.nl/logo.png');
    final remove = tester.widget<SettingsButton>(_key('settings-logo-remove'));
    expect(remove.variant, SettingsButtonVariant.danger);
    final upload = tester.widget<SettingsButton>(_key('settings-logo-upload'));
    expect(upload.variant, SettingsButtonVariant.secondary);
  });

  testWidgets('diensttypes tonen het getekende icoon', (tester) async {
    await _open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, _key('settings-row-types'));
    final row = _key('settings-duty-12');
    expect(row, findsOneWidget);
    expect(find.descendant(of: row, matching: find.byType(Glyph)), findsOne);
  });
}
