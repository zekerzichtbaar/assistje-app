import 'package:assistje/core/session/models/team_membership.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/features/profile/application/profile_controller.dart';
import 'package:assistje/features/profile/application/shirt_number_ask.dart';
import 'package:assistje/features/profile/presentation/widgets/shirt_number_ask_card.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/widgets/widget_harness.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/test_app.dart';
import 'profile_fixtures.dart';

const _profile = 'GET /teams/3/profile';
const _patch = 'PATCH /teams/3/profile/shirt-number';

Map<String, dynamic> _noNumber() =>
    ProfileFixtures.player()..['shirt_number'] = null;

/// Dio werkt met timers: die lopen in een widgettest alleen door als er
/// frames gepompt worden (een kale `await` blijft hangen).
Future<void> frames(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  late TestBackend backend;
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester, {
    String role = 'player',
    Map<String, dynamic>? player,
    bool done = false,
  }) async {
    backend = TestBackend(
      token: '12|abc',
      prefs: {if (done) ShirtNumberAskStore.key(7, 3): true},
    );
    await backend.init();
    backend.http
      ..on('GET /me', 200, ApiFixtures.meResponse())
      ..on(
        _profile,
        200,
        ProfileFixtures.profile(player: player ?? _noNumber()),
      )
      ..on(
        _patch,
        200,
        ProfileFixtures.profile(
          player: ProfileFixtures.player()..['shirt_number'] = 10,
        ),
      );
    container = backend.container();
    addTearDown(container.dispose);
    final membership = TeamMembership.fromJson(
      ApiFixtures.membership(role: role),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(
            testTeamHex,
          ).copyWith(platform: TargetPlatform.iOS),
          locale: const Locale('nl'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: ShirtNumberAskCard(membership: membership)),
        ),
      ),
    );
    await frames(tester);
  }

  Finder card() => find.byKey(const ValueKey('shirt-ask-card'));

  testWidgets('speler zonder nummer: Daan vraagt erom, wieltje, opgeslagen', (
    tester,
  ) async {
    await pump(tester);
    expect(card(), findsOneWidget);
    expect(find.text('Hé Sam, welk rugnummer heb jij?'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('shirt-ask-pick')));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoPicker), findsOneWidget);
    // Het wieltje begint op 10.
    await tester.tap(find.byKey(const ValueKey('picker-done')));
    await frames(tester);

    final sent = backend.http.requestsTo(_patch).single;
    expect(sent.body, {'shirt_number': 10});
    expect(card(), findsNothing);
    expect(
      container.read(profileControllerProvider(3)).value?.player?.shirtNumber,
      10,
    );
    expect(container.read(shirtNumberAskStoreProvider).isDone(7, 3), isTrue);
    expect(find.text('Nummer 10, genoteerd!'), findsOneWidget);
    // De notitie van Daan verdwijnt vanzelf.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('kruisje: weg en nooit meer gevraagd, geen verzoek', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('shirt-ask-dismiss')));
    await tester.pumpAndSettle();
    expect(card(), findsNothing);
    expect(backend.http.requestsTo(_patch), isEmpty);
    expect(container.read(shirtNumberAskStoreProvider).isDone(7, 3), isTrue);
  });

  testWidgets('al een nummer: geen kaartje', (tester) async {
    await pump(tester, player: ProfileFixtures.player());
    expect(card(), findsNothing);
  });

  testWidgets('toeschouwer of al gevraagd: geen kaartje en geen profiel', (
    tester,
  ) async {
    await pump(tester, role: 'spectator');
    expect(card(), findsNothing);
    expect(backend.http.requestsTo(_profile), isEmpty);

    await pump(tester, done: true);
    expect(card(), findsNothing);
    expect(backend.http.requestsTo(_profile), isEmpty);
  });

  testWidgets('bezette nummers staan niet in het wieltje', (tester) async {
    await pump(
      tester,
      player: _noNumber()..['taken_shirt_numbers'] = [9, 10, 11],
    );
    await tester.tap(find.byKey(const ValueKey('shirt-ask-pick')));
    await tester.pumpAndSettle();
    expect(find.text('10'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('picker-done')));
    await frames(tester);
    expect(backend.http.requestsTo(_patch).single.body, {'shirt_number': 12});
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('net door een ander gekozen: zegt van wie, kaartje blijft', (
    tester,
  ) async {
    await pump(tester);
    backend.http.on(_patch, 422, {
      'message': 'Nummer 10 is al van Joris. Kies een ander nummer.',
      'errors': {
        'shirt_number': ['Nummer 10 is al van Joris. Kies een ander nummer.'],
      },
    });
    await tester.tap(find.byKey(const ValueKey('shirt-ask-pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-done')));
    await frames(tester);
    expect(
      find.text('Nummer 10 is al van Joris. Kies een ander nummer.'),
      findsOneWidget,
    );
    expect(card(), findsOneWidget);
    // The taken numbers are fetched again for the next try.
    expect(backend.http.requestsTo(_profile), hasLength(2));
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });
}
