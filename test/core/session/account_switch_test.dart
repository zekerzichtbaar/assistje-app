import 'dart:io';

import 'package:assistje/core/auth/auth_controller.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/features/agenda/application/agenda_controller.dart';
import 'package:assistje/features/wrapped/application/wrapped_status_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';
import '../../helpers/test_app.dart';

/// Twee mensen van hetzelfde team op één telefoon: de tweede ziet nooit iets
/// van de eerste, ook niet als zijn eigen gegevens niet binnenkomen.
const _agenda = 'GET /teams/3/agenda';

Map<String, dynamic> _agendaOf(String title) => ApiFixtures.agendaResponse(
  upcoming: [
    ApiFixtures.agendaEvent(
      type: 'training',
      title: title,
      myStatus: 'present',
    ),
  ],
  upcomingDuties: const [],
  birthdays: const [],
);

void main() {
  Future<(ProviderContainer, TestBackend)> open(WidgetTester tester) async {
    final app = await pumpSignedIn(
      tester,
      teams: [ApiFixtures.membership()],
      agenda: _agendaOf('Van de eerste'),
    );
    await tester.pumpAndSettle();
    expect(app.$1.read(agendaControllerProvider(3)).value, isNotNull);
    return app;
  }

  Future<void> expectNothingLeft(
    WidgetTester tester,
    ProviderContainer container,
    TestBackend backend,
    Future<void> Function() switchAccount,
  ) async {
    await switchAccount();
    backend.http.on(_agenda, 500, {'message': 'Kapot'});
    final seen = <AgendaState?>[];
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (container.exists(agendaControllerProvider(3)) &&
          container.read(meProvider).value != null) {
        seen.add(container.read(agendaControllerProvider(3)).value);
      }
    }
    expect(find.byKey(const Key('glass-tab-bar')), findsOneWidget);
    expect(seen, isNotEmpty);
    expect(seen.nonNulls, isEmpty);
  }

  testWidgets('uitloggen en een ander logt in', (tester) async {
    final (container, backend) = await open(tester);
    final auth = container.read(authControllerProvider.notifier);
    await expectNothingLeft(tester, container, backend, () async {
      backend.http
        ..on('POST /auth/logout', 204)
        ..on('POST /auth/exchange', 200, ApiFixtures.exchangeResponse());
      await tester.runAsync(auth.logout);
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => auth.signInWithCode(email: 'b@example.com', code: '042917'),
      );
    });
  });

  testWidgets('een ander doet mee via een link, zonder uitloggen', (
    tester,
  ) async {
    final (container, backend) = await open(tester);
    final auth = container.read(authControllerProvider.notifier);
    await expectNothingLeft(tester, container, backend, () async {
      container.read(routerProvider).go(AppRoutes.signup);
      await tester.pumpAndSettle();
      await tester.runAsync(() => auth.adoptToken('9|b'));
      container.read(routerProvider).go(AppRoutes.agenda);
    });
  });

  // A screen you left keeps its data for a while, with nobody listening.
  test('een scherm dat al dicht is, bewaart niets voor de volgende', () async {
    final backend = TestBackend(token: '12|abc');
    await backend.init();
    backend.http
      ..on('GET /me', 200, ApiFixtures.meResponse())
      ..on(_agenda, 200, _agendaOf('Van de eerste'));
    final container = backend.container();
    addTearDown(container.dispose);
    container.listen(meProvider, (_, _) {});
    await container.read(meProvider.future);
    final provider = agendaControllerProvider(3);
    final first = container.listen(provider, (_, _) {});
    await container.read(provider.future);
    first.close();
    await pumpEventQueue();
    expect(container.read(provider).value, isNotNull, reason: 'bewaard');

    backend.http.on(_agenda, 500, {'message': 'Kapot'});
    await container.read(authControllerProvider.notifier).adoptToken('9|b');
    await container.read(meProvider.future);
    final seen = <AgendaState?>[];
    container.listen(
      provider,
      (_, next) => seen.add(next.value),
      fireImmediately: true,
    );
    await pumpEventQueue();
    expect(seen, isNotEmpty);
    expect(seen.nonNulls, isEmpty);
  });

  test('ook de terugblik niet', () async {
    const route = 'GET /teams/3/wrapped';
    final backend = TestBackend(token: '12|abc');
    await backend.init();
    backend.http.on('GET /me', 200, ApiFixtures.meResponse());
    final container = backend.container();
    addTearDown(container.dispose);
    container.listen(meProvider, (_, _) {});
    await container.read(meProvider.future);
    container.listen(wrappedStatusProvider, (_, _) {}).close();
    await pumpEventQueue();
    await container.read(authControllerProvider.notifier).adoptToken('9|b');
    await container.read(meProvider.future);
    container.listen(wrappedStatusProvider, (_, _) {});
    await pumpEventQueue();
    expect(backend.http.requestsTo(route), hasLength(2));
  });

  // Riverpod keeps the old value of a provider that merely rebuilds; only
  // autoDispose providers can really be dropped at the next login.
  test('elke provider die op de login let, is op te ruimen', () {
    final offenders = [
      for (final file
          in Directory('lib/features')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart')))
        if (RegExp(
          r'(AsyncNotifier|Future|Stream)Provider\s*(\.family)?\s*<',
        ).hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(offenders, isEmpty);
  });
}
