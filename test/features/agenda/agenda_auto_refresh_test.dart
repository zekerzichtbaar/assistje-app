import 'package:assistje/core/api/cache_for.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/features/absences/application/absences_controller.dart';
import 'package:assistje/features/agenda/application/agenda_controller.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/event/application/event_detail_controller.dart';
import 'package:assistje/features/players/application/player_detail_controller.dart';
import 'package:assistje/features/profile/application/profile_controller.dart';
import 'package:assistje/features/report/application/report_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/shell.dart';
import '../../helpers/test_app.dart';
import '../absences/absences_fixtures.dart';
import '../event/event_fixtures.dart';
import '../profile/profile_fixtures.dart';
import '../report/report_fixtures.dart';
import '../team/roster_fixtures.dart';

/// B-043: de agenda en een geopend event lopen vanzelf mee met wat er
/// elders verandert.
const _agenda = 'GET /teams/3/agenda';
const _detail = 'GET /teams/3/events/412';
const _rsvp = 'PATCH /teams/3/events/412/attendance';
const EventKey _key = (teamId: 3, eventId: 412);

const _cancelledAt = '2099-10-01T10:00:00+02:00';

Map<String, dynamic> _training({
  String? cancelledAt,
  String myStatus = 'pending',
}) => ApiFixtures.agendaResponse(
  upcoming: [
    ApiFixtures.agendaEvent(
      type: 'training',
      title: 'Training',
      cancelledAt: cancelledAt,
      myStatus: myStatus,
    ),
  ],
  upcomingDuties: const [],
  birthdays: const [],
);

void _resume(WidgetTester tester) => tester.binding
  ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
  ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);

void _later() =>
    cacheClock = () => DateTime.now().add(const Duration(minutes: 2));

void main() {
  tearDown(() => cacheClock = DateTime.now);

  group('in de app', () {
    late FakeHttpAdapter api;

    int agendaCalls() => api.requestsTo(_agenda).length;

    Future<ProviderContainer> open(WidgetTester tester) async {
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership()],
        agenda: _training(),
        setup: (http) {
          api = http;
          http.on(_detail, 200, EventFixtures.eventDetail());
        },
      );
      await tester.pumpAndSettle();
      expect(find.text('Afgelast'), findsNothing);
      return container;
    }

    testWidgets('app weer open: de afgelasting staat er vanzelf', (
      tester,
    ) async {
      await open(tester);
      api.on(_agenda, 200, _training(cancelledAt: _cancelledAt));

      // Net geladen: geen nieuw verzoek.
      final before = agendaCalls();
      _resume(tester);
      await tester.pumpAndSettle();
      expect(agendaCalls(), before);

      _later();
      _resume(tester);
      await tester.pump();
      expect(find.byKey(const ValueKey('e-412')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Afgelast'), findsOneWidget);
      expect(agendaCalls(), before + 1);
    });

    testWidgets('app weer open zonder verbinding: stil, alles blijft staan', (
      tester,
    ) async {
      await open(tester);
      api.on(_agenda, 500, {'message': 'Kapot'});
      _later();
      _resume(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('e-412')), findsOneWidget);
      expect(find.byKey(const ValueKey('agenda-error')), findsNothing);
      expect(find.text('Kapot'), findsNothing);
    });

    testWidgets('app weer open op een event: het event en daarna de agenda', (
      tester,
    ) async {
      final container = await open(tester);
      await tester.tap(find.byKey(const ValueKey('e-412')));
      await tester.pumpAndSettle();
      final details = api.requestsTo(_detail).length;

      _later();
      _resume(tester);
      await tester.pumpAndSettle();
      expect(api.requestsTo(_detail).length, details + 1);

      api.on(_agenda, 200, _training(cancelledAt: _cancelledAt));
      container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(find.text('Afgelast'), findsOneWidget);
    });

    testWidgets('terug van een event: ververst; een tabwissel niet', (
      tester,
    ) async {
      final container = await open(tester);
      await tester.tap(find.byKey(const ValueKey('e-412')));
      await tester.pumpAndSettle();
      final before = agendaCalls();
      api.on(_agenda, 200, _training(cancelledAt: _cancelledAt));
      container.read(routerProvider).pop();
      await tester.pumpAndSettle();
      expect(find.text('Afgelast'), findsOneWidget);
      expect(agendaCalls(), before + 1);

      _later();
      container.read(routerProvider).go(AppRoutes.more);
      await tester.pumpAndSettle();
      container.read(routerProvider).go(AppRoutes.agenda);
      await tester.pumpAndSettle();
      expect(agendaCalls(), before + 1);
    });
  });

  group('na een wijziging', () {
    late TestBackend backend;
    late ProviderContainer container;

    Future<void> start(void Function(FakeHttpAdapter http) setup) async {
      backend = TestBackend(token: '12|abc');
      await backend.init();
      backend.http
        ..on(_agenda, 200, _training())
        ..on(_detail, 200, EventFixtures.eventDetail())
        ..on('GET /teams/3/profile', 200, ProfileFixtures.profile());
      setup(backend.http);
      container = backend.container();
      addTearDown(container.dispose);
      container
        ..listen(agendaControllerProvider(3), (_, _) {})
        ..listen(eventDetailControllerProvider(_key), (_, _) {});
      await container.read(agendaControllerProvider(3).future);
      await container.read(eventDetailControllerProvider(_key).future);
    }

    int calls(String route) => backend.http.requestsTo(route).length;

    /// [action] haalt de agenda (en met [event] ook het event) opnieuw op.
    Future<void> expectRefresh(
      Future<Object?> Function() action, {
      bool event = true,
    }) async {
      final agenda = calls(_agenda);
      final detail = calls(_detail);
      await action();
      await pumpEventQueue();
      expect(calls(_agenda), agenda + 1);
      if (event) expect(calls(_detail), detail + 1);
    }

    test('vakantie en vaste dag, erbij en weg', () async {
      await start(
        (http) => http
          ..on('POST /teams/3/vacations', 201, AbsencesFixtures.vacation())
          ..on('DELETE /teams/3/vacations/5', 204)
          ..on('DELETE /teams/3/standing-absences/1', 204),
      );
      container.listen(absencesControllerProvider(3), (_, _) {});
      await container.read(absencesControllerProvider(3).future);
      final absences = container.read(absencesControllerProvider(3).notifier);

      await expectRefresh(
        () =>
            absences.addVacation(startsOn: '2026-10-20', endsOn: '2026-10-27'),
      );
      await expectRefresh(() => absences.removeVacation(5));
      await expectRefresh(() => absences.toggleStandingDay(2));
    });

    test('blessure van jezelf', () async {
      await start(
        (http) => http.on(
          'PATCH /teams/3/profile/injury',
          200,
          ProfileFixtures.profile(
            player: ProfileFixtures.player(injured: true),
          ),
        ),
      );
      container.listen(profileControllerProvider(3), (_, _) {});
      await container.read(profileControllerProvider(3).future);
      await expectRefresh(
        () => container
            .read(profileControllerProvider(3).notifier)
            .setInjured(injured: true),
      );
    });

    test('blessure van een speler, door de trainer', () async {
      await start(
        (http) => http
          ..on(
            'GET /teams/3/players/14',
            200,
            RosterFixtures.managedPlayerDetail(),
          )
          ..on('PATCH /teams/3/players/14/injury', 200, {
            'data': {'is_injured': true},
          }),
      );
      const PlayerKey key = (teamId: 3, playerId: 14);
      container.listen(playerDetailControllerProvider(key), (_, _) {});
      await container.read(playerDetailControllerProvider(key).future);
      await expectRefresh(
        () => container
            .read(playerDetailControllerProvider(key).notifier)
            .setInjured(injured: true),
      );
    });

    test('uitslag', () async {
      await start(
        (http) => http
          ..on(
            ReportFixtures.get,
            200,
            ReportFixtures.wrap(ReportFixtures.setsData()),
          )
          ..on(
            ReportFixtures.score,
            200,
            ReportFixtures.wrap(ReportFixtures.setsData()),
          ),
      );
      container.listen(reportControllerProvider(_key), (_, _) {});
      await container.read(reportControllerProvider(_key).future);
      await expectRefresh(
        () => container
            .read(reportControllerProvider(_key).notifier)
            .saveScore(2, 1),
      );
    });

    test('eigen antwoord: de telling komt daarna van de server', () async {
      await start(
        (http) => http.on(
          _rsvp,
          200,
          ApiFixtures.attendanceResponse(status: 'present', reason: null),
        ),
      );
      await expectRefresh(
        () => container
            .read(agendaControllerProvider(3).notifier)
            .rsvp(412, AttendanceStatus.present),
        event: false,
      );
    });

    test('een verversing die al liep zet je antwoord niet terug', () async {
      var saved = false;
      await start((http) {
        http.routes[_agenda] = (_) => FakeResponse(
          200,
          _training(myStatus: saved ? 'present' : 'pending'),
        );
        http.routes[_rsvp] = (_) {
          saved = true;
          return FakeResponse(
            200,
            ApiFixtures.attendanceResponse(status: 'present', reason: null),
          );
        };
      });
      final provider = agendaControllerProvider(3);
      for (final refresh in <void Function()>[
        () => container.read(provider.notifier).refresh(),
        () {
          container
            ..invalidate(provider)
            ..read(provider);
        },
      ]) {
        saved = false;
        await container.read(provider.notifier).refresh();
        final seen = <AttendanceStatus?>[];
        final sub = container.listen(
          provider,
          (_, next) => seen.add(next.value?.data.upcoming.single.myStatus),
        );
        refresh();
        await container
            .read(provider.notifier)
            .rsvp(412, AttendanceStatus.present);
        await pumpEventQueue();
        sub.close();
        expect(seen.skipWhile((s) => s != AttendanceStatus.present).toSet(), {
          AttendanceStatus.present,
        });
      }
    });

    test('stil verversen houdt het grotere venster', () async {
      await start((_) {});
      final provider = agendaControllerProvider(3);
      await container.read(provider.notifier).loadMore();
      container.invalidate(provider);
      await container.read(provider.future);
      expect(
        backend.http
            .requestsTo(_agenda)
            .last
            .options
            .uri
            .queryParameters['limit'],
        '60',
      );
      expect(container.read(provider).requireValue.limit, 60);
    });
  });
}
