import 'package:assistje/core/api/cache_for.dart';
import 'package:assistje/features/absences/application/absences_controller.dart';
import 'package:assistje/features/agreements/application/agreements_controller.dart';
import 'package:assistje/features/duties/application/duties_controller.dart';
import 'package:assistje/features/duties/application/duty_overview_controller.dart';
import 'package:assistje/features/feedback/application/feedback_controller.dart';
import 'package:assistje/features/fines/application/fines_controller.dart';
import 'package:assistje/features/hall_of_fame/application/hall_of_fame_controller.dart';
import 'package:assistje/features/messages/application/messages_controller.dart';
import 'package:assistje/features/notifications/application/notification_preferences_controller.dart';
import 'package:assistje/features/poule/application/poule_controller.dart';
import 'package:assistje/features/profile/application/profile_controller.dart';
import 'package:assistje/features/savings/application/savings_controller.dart';
import 'package:assistje/features/stats/application/stats_controller.dart';
import 'package:assistje/features/stats/data/stats_repository.dart';
import 'package:assistje/features/team/application/roster_controller.dart';
import 'package:assistje/features/wheel/application/wheel_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/fines/fines_fixtures.dart';
import '../../features/hall_of_fame/hall_of_fame_fixtures.dart';
import '../../features/stats/stats_fixtures.dart';
import '../../features/wheel/wheel_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/test_app.dart';

/// Whoever leaves the app open for a day must not keep looking at yesterday.
void main() {
  late DateTime now;
  late TestBackend backend;
  late ProviderContainer container;

  setUp(() async {
    now = DateTime(2026, 11, 6, 9);
    cacheClock = () => now;
    backend = TestBackend(token: '12|abc');
    await backend.init();
    container = backend.container();
  });
  tearDown(() {
    container.dispose();
    cacheClock = DateTime.now;
  });

  Future<ProviderSubscription<Object?>> open(
    ProviderListenable<Object?> provider,
  ) async {
    final screen = container.listen(provider, (_, _) {}, onError: (_, _) {});
    await pumpEventQueue();
    return screen;
  }

  final screens = <String, ProviderListenable<Object?>>{
    'boetepot': finesControllerProvider(3),
    'statistieken': statsControllerProvider(3),
    'ranking': hallOfFameControllerProvider(3),
    'spaarpotten': savingsListControllerProvider(3),
    'diensten': dutiesControllerProvider(3),
    'dienstenoverzicht': dutyOverviewControllerProvider(3),
    'selectie': rosterControllerProvider(3),
    'berichten': messagesControllerProvider(3),
    'afspraken': agreementsControllerProvider(3),
    'radje': wheelControllerProvider(3),
    'poule': pouleControllerProvider(3),
    'feedback': feedbackControllerProvider(3),
    'profiel': profileControllerProvider(3),
    'afwezigheid': absencesControllerProvider(3),
    'meldingvoorkeuren': notificationPreferencesControllerProvider,
  };

  for (final MapEntry(key: name, value: provider) in screens.entries) {
    test('$name: opnieuw geopend na tien uur haalt opnieuw op', () async {
      (await open(provider)).close();
      await pumpEventQueue();
      final before = backend.http.requests.length;
      expect(before, greaterThan(0));

      now = now.add(const Duration(hours: 10));
      notifyAppResumed();
      await pumpEventQueue();
      expect(
        backend.http.requests.length,
        before,
        reason: 'niemand kijkt ernaar',
      );

      await open(provider);
      expect(backend.http.requests.length, before + 1);
    });

    test('$name: open terwijl de app terugkomt haalt opnieuw op', () async {
      await open(provider);
      final before = backend.http.requests.length;

      notifyAppResumed();
      await pumpEventQueue();
      expect(backend.http.requests.length, before, reason: 'nog vers');

      now = now.add(const Duration(minutes: 2));
      notifyAppResumed();
      await pumpEventQueue();
      expect(backend.http.requests.length, before + 1);
      notifyAppResumed();
      await pumpEventQueue();
      expect(backend.http.requests.length, before + 1, reason: 'weer vers');
    });
  }

  test('wat je koos blijft staan bij het verversen', () async {
    backend.http.routes['GET /teams/3/fines'] = (request) {
      final period = request.options.uri.queryParameters['period'];
      return FakeResponse(
        200,
        FinesFixtures.overview(
          period == null
              ? const {}
              : {
                  'period': {'id': int.parse(period), 'name': 'Q3 2026'},
                },
        ),
      );
    };
    backend.http.routes['GET /teams/3/stats'] = (request) {
      final query = request.options.uri.queryParameters;
      return FakeResponse(
        200,
        StatsFixtures.response({
          'window': query['window'] ?? 'season',
          'season_id': int.tryParse(query['season'] ?? '') ?? 4,
        }),
      );
    };
    backend.http.routes['GET /teams/3/hall-of-fame'] = (request) {
      final query = request.options.uri.queryParameters;
      return FakeResponse(200, {
        'data': HallOfFameFixtures.rich({
          'season_id': int.tryParse(query['season'] ?? '') ?? 4,
          'period_id': int.tryParse(query['period'] ?? ''),
        }),
      });
    };
    backend.http.on('GET /teams/3/wheel', 200, WheelFixtures.overview());

    final fines = finesControllerProvider(3);
    final stats = statsControllerProvider(3);
    final ranking = hallOfFameControllerProvider(3);
    final wheel = wheelControllerProvider(3);
    final open4 = [
      for (final provider in [fines, stats, ranking, wheel])
        await open(provider),
    ];
    await container.read(fines.notifier).selectPeriod(6);
    await container.read(stats.notifier).selectWindow(StatsWindow.last5);
    await container.read(ranking.notifier).selectPeriod(2);
    container.read(wheel.notifier).fill(['p17', 'p18']);

    void expectChosen() {
      expect(container.read(fines).value?.overview.period.id, 6);
      expect(container.read(stats).value?.window, StatsWindow.last5);
      expect(container.read(ranking).value?.selectedPeriodId, 2);
      expect(container.read(wheel).value?.selected, {'p17', 'p18'});
    }

    // On screen.
    var before = backend.http.requests.length;
    now = now.add(const Duration(minutes: 2));
    notifyAppResumed();
    await pumpEventQueue();
    expect(backend.http.requests.length, before + 4);
    expectChosen();

    // Closed for a moment and opened again.
    for (final screen in open4) {
      screen.close();
    }
    await pumpEventQueue();
    before = backend.http.requests.length;
    now = now.add(const Duration(minutes: 2));
    for (final provider in [fines, stats, ranking, wheel]) {
      await open(provider);
    }
    expect(backend.http.requests.length, before + 4);
    expectChosen();
  });

  test('zonder verbinding blijft staan wat er stond', () async {
    const route = 'GET /teams/3/fines';
    backend.http.on(route, 200, FinesFixtures.overview());
    final fines = finesControllerProvider(3);
    await open(fines);
    backend.http.on(route, 500, {'message': 'Kapot'});
    now = now.add(const Duration(minutes: 2));
    notifyAppResumed();
    await pumpEventQueue();
    expect(container.read(fines).hasError, isFalse);
    expect(container.read(fines).value, isNotNull);
  });
}
