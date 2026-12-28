import 'package:assistje/core/shell/shell_bar.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/features/duties/presentation/duties_screen.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';

/// Diensten zonder diensttypes (404) bij iemand die de instellingen niet mag
/// openen. In de app komt alleen de trainer op /duties (de router stuurt de
/// rest weg); daarom het scherm hier los, zonder router.
Future<void> _pumpAs(WidgetTester tester, String role) async {
  final backend = TestBackend(token: '12|abc');
  await backend.init();
  backend.http
    ..on(
      'GET /me',
      200,
      ApiFixtures.meResponse(teams: [ApiFixtures.membership(role: role)]),
    )
    ..on('GET /teams/3/duties', 404, {'message': 'Not found.'});
  final container = backend.container();
  addTearDown(container.dispose);
  final controller = ShellBarController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('nl'),
        theme: AppTheme.light('#006837'),
        builder: (context, child) =>
            ShellBarScope(controller: controller, child: child!),
        home: const DutiesScreen(),
      ),
    ),
  );
  await pumpUntilFound(tester, find.byKey(const ValueKey('duties-not-found')));
}

void main() {
  testWidgets('speler: nog geen diensten, zonder knop', (tester) async {
    await _pumpAs(tester, 'player');

    expect(find.text('Nog geen diensten'), findsOneWidget);
    expect(find.byKey(const ValueKey('duties-to-settings')), findsNothing);
    expect(find.byKey(const ValueKey('duties-retry')), findsNothing);
  });

  testWidgets('trainer: wel de knop Naar Instellingen', (tester) async {
    await _pumpAs(tester, 'trainer');

    expect(find.byKey(const ValueKey('duties-to-settings')), findsOneWidget);
    expect(find.text('Naar Instellingen'), findsOneWidget);
  });
}
