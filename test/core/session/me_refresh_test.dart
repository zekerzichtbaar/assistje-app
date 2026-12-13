import 'dart:io';

import 'package:assistje/core/auth/auth_controller.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';
import '../../helpers/test_app.dart';

/// `/me` blijft vers zonder herstart: rollen, teams en functies veranderen ook
/// buiten deze app.
void main() {
  Map<String, dynamic> me({bool fines = false, bool second = false}) =>
      ApiFixtures.meResponse(
        teams: [
          ApiFixtures.membership(features: {'fines': fines}),
          if (second) ApiFixtures.zwaluwenMembership(),
        ],
      );

  void resume(WidgetTester tester) => tester.binding
    ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
    ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);

  tearDown(() => meClock = DateTime.now);

  testWidgets('terug in de app: een nieuwe functie staat meteen onder Meer', (
    tester,
  ) async {
    final (container, backend) = await pumpSignedIn(
      tester,
      teams: [
        ApiFixtures.membership(features: {'fines': false}),
      ],
    );
    container.read(routerProvider).go(AppRoutes.more);
    await tester.pumpAndSettle();
    final fines = find.byKey(const ValueKey('menu-fines'));
    expect(fines, findsNothing);
    backend.http.on('GET /me', 200, me(fines: true));

    // Net geladen: geen nieuw verzoek.
    final before = backend.http.requestsTo('GET /me').length;
    resume(tester);
    await tester.pumpAndSettle();
    expect(backend.http.requestsTo('GET /me').length, before);

    meClock = () => DateTime.now().add(const Duration(minutes: 2));
    resume(tester);
    // Stil: je blijft op Meer staan, zonder laadscherm.
    await tester.pump();
    expect(find.byKey(const Key('more-list')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(fines, findsOneWidget);
    expect(container.read(routerProvider).state.uri.path, AppRoutes.more);
  });

  testWidgets('terug zonder verbinding: alles blijft staan', (tester) async {
    final (container, backend) = await pumpSignedIn(
      tester,
      teams: [
        ApiFixtures.membership(features: {'fines': true}),
      ],
    );
    container.read(routerProvider).go(AppRoutes.more);
    await tester.pumpAndSettle();
    backend.http.routes['GET /me'] = (request) => throw DioException(
      requestOptions: request.options,
      type: DioExceptionType.connectionError,
      error: const SocketException('geen verbinding'),
    );

    meClock = () => DateTime.now().add(const Duration(minutes: 2));
    resume(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('menu-fines')), findsOneWidget);
    expect(container.read(meProvider).hasError, isFalse);
  });

  testWidgets('Geen team: "Kijk opnieuw" brengt je naar je nieuwe team', (
    tester,
  ) async {
    final (container, backend) = await pumpSignedIn(
      tester,
      teams: const [],
      waitFor: find.byKey(const Key('no-team-check')),
    );
    final check = find.byKey(const Key('no-team-check'));
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.text('Je zit nog niet in een team.'), findsOneWidget);

    backend.http
      ..on('GET /me', 200, me())
      ..on('GET /teams/3/agenda', 200, ApiFixtures.emptyAgendaResponse());
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('no-team-screen')), findsNothing);
    expect(container.read(currentMembershipProvider)?.team.id, 3);
  });

  test(
    'uitloggen terwijl de verversing loopt: de oude /me telt niet',
    () async {
      final backend = TestBackend(token: '12|abc');
      await backend.init();
      backend.http.on('GET /me', 200, me());
      final container = backend.container();
      addTearDown(container.dispose);
      container.listen(meProvider, (_, _) {});
      await pumpEventQueue(times: 50);
      expect(container.read(meProvider).value, isNotNull);

      final refresh = container.read(meProvider.notifier).refreshQuietly();
      await container.read(authControllerProvider.notifier).logout();
      expect(await refresh, isFalse);
      await pumpEventQueue(times: 50);
      expect(container.read(meProvider).value, isNull);
    },
  );
}
