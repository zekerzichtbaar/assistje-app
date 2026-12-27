import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'attendance_fixtures.dart';

const _base = '/teams/3/events/412';
const _index = 'GET $_base/attendance';
const _options = 'GET $_base/guests/options';
const _guests = 'POST $_base/guests';

/// Trainer met posities in het sportprofiel (nooit een sport hardcoden: de
/// namen komen uit het profiel).
Map<String, dynamic> _trainer() => {
  ...ApiFixtures.membership(role: 'trainer'),
  'sport': {
    'key': 'football',
    'positions': {'K': 'Keeper', 'A': 'Aanvaller', 'MF': 'Middenvelder'},
  },
};

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [_trainer()],
    setup: setup,
  );
  unawaited(
    container.read(routerProvider).push('${AppRoutes.event(412)}/attendance'),
  );
  await pumpUntilFound(tester, find.byKey(const ValueKey('attendance-screen')));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('toont opkomst, spelers per antwoord, staf en gasten', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 200, AttendanceFixtures.attendance()),
    );

    expect(currentTitle(tester), 'Aanwezigheid');
    expect(
      find.byKey(const ValueKey('attendance-event-title')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('event-responses')), findsOneWidget);
    // Iedereen in één lijst, in de volgorde van de server.
    expect(find.byKey(const ValueKey('attendance-list')), findsOneWidget);
    expect(find.text('Kees Jansen'), findsOneWidget);
    // Positienaam uit het sportprofiel.
    expect(find.text('Keeper'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('attendance-vacation-player-42')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('attendance-standing-player-43')),
      findsOneWidget,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('attendance-row-player-88')),
    );
    expect(
      find.byKey(const ValueKey('attendance-row-staff-51')),
      findsOneWidget,
    );
    expect(find.text('Trainer Tom'), findsOneWidget);
    expect(find.text('Gerrit Gast'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('attendance-remove-player-88')),
      findsOneWidget,
    );
    // Alleen gasten hebben een prullenbak.
    expect(
      find.byKey(const ValueKey('attendance-remove-player-37')),
      findsNothing,
    );
  });

  testWidgets('skeleton tijdens laden', (tester) async {
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [_trainer()],
      setup: (http) => http.on(_index, 200, AttendanceFixtures.attendance()),
    );
    unawaited(
      container.read(routerProvider).push('${AppRoutes.event(412)}/attendance'),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('attendance-loading')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('attendance-loading')), findsNothing);
    expect(find.text('Kees Jansen'), findsOneWidget);
  });

  testWidgets('403: alleen voor de trainer', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 403, {'message': 'Nee.'}),
    );
    expect(find.byKey(const ValueKey('attendance-forbidden')), findsOneWidget);
    expect(currentTitle(tester), 'Aanwezigheid');
  });

  testWidgets('404: event niet gevonden', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 404, {'message': 'Weg.'}),
    );
    expect(find.byKey(const ValueKey('attendance-not-found')), findsOneWidget);
  });

  testWidgets('500: fout met opnieuw proberen', (tester) async {
    var calls = 0;
    await _open(
      tester,
      setup: (http) => http.routes[_index] = (_) {
        calls++;
        return calls == 1
            ? const FakeResponse(500, {'message': 'Kapot.'})
            : FakeResponse(200, AttendanceFixtures.attendance());
      },
    );
    expect(find.byKey(const ValueKey('attendance-error')), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('attendance-retry')));
    expect(find.text('Kees Jansen'), findsOneWidget);
  });

  testWidgets('afgelast: melding, niets te tikken, geen gast toevoegen', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(
        _index,
        200,
        AttendanceFixtures.attendance(
          canEdit: false,
          cancelledAt: '2026-10-12T10:00:00+02:00',
        ),
      ),
    );

    expect(find.byKey(const ValueKey('attendance-locked')), findsOneWidget);
    expect(find.text('Afgelast. Aanwezigheid staat vast.'), findsOneWidget);
    expect(find.byKey(const ValueKey('attendance-add-guest')), findsNothing);
    expect(
      find.byKey(const ValueKey('attendance-remove-player-88')),
      findsNothing,
    );
  });

  testWidgets('bestaande gast toevoegen', (tester) async {
    var added = false;
    final (_, http) = await _open(
      tester,
      setup: (http) {
        http.routes[_index] = (_) => FakeResponse(
          200,
          AttendanceFixtures.attendance(
            rows: [
              AttendanceFixtures.row(playerId: 37, name: 'Kees Jansen'),
              if (added)
                AttendanceFixtures.row(
                  playerId: 89,
                  name: 'Gijs Gast',
                  isGuest: true,
                  status: 'present',
                ),
            ],
          ),
        );
        http.routes[_guests] = (_) {
          added = true;
          return FakeResponse(201, AttendanceFixtures.guest());
        };
        http.on(_options, 200, AttendanceFixtures.options());
      },
    );

    expect(find.text('Gijs Gast'), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('attendance-add-guest')));
    expect(find.byKey(const ValueKey('guest-options')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('guest-option-89')));
    await tester.pumpAndSettle();

    expect(http.requestsTo(_guests).single.body, {'existing_player_id': 89});
    expect(find.text('Gast toegevoegd'), findsOneWidget);
    expect(find.byKey(const ValueKey('guest-options')), findsNothing);
    expect(find.text('Gijs Gast'), findsOneWidget);
  });

  testWidgets('nieuwe gast: 422 inline, daarna toegevoegd', (tester) async {
    var calls = 0;
    final (_, http) = await _open(
      tester,
      setup: (http) {
        http
          ..on(_index, 200, AttendanceFixtures.attendance())
          ..on(_options, 200, AttendanceFixtures.options(list: []));
        http.routes[_guests] = (_) {
          calls++;
          return calls == 1
              ? const FakeResponse(422, {
                  'message': 'Ongeldig rugnummer.',
                  'errors': {
                    'shirt_number': ['Kies een rugnummer van 1 tot 99.'],
                  },
                })
              : FakeResponse(201, AttendanceFixtures.guest(name: 'Nina'));
        };
      },
    );

    await _tap(tester, find.byKey(const ValueKey('attendance-add-guest')));
    expect(find.byKey(const ValueKey('guest-options-empty')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('guest-name')), 'Nina');
    await tester.enterText(find.byKey(const ValueKey('guest-shirt')), '0');
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('guest-submit')));

    expect(find.text('Kies een rugnummer van 1 tot 99.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('guest-shirt')), '44');
    await _tap(tester, find.byKey(const ValueKey('guest-position')));
    await tester.tap(find.text('MF · Middenvelder').last);
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('guest-submit')));

    expect(http.requestsTo(_guests).last.body, {
      'name': 'Nina',
      'shirt_number': 44,
      'position': 'MF',
    });
    expect(find.text('Gast toegevoegd'), findsOneWidget);
  });

  testWidgets('gast weghalen na bevestiging', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, AttendanceFixtures.attendance())
        ..on('DELETE $_base/guests/88', 200, AttendanceFixtures.options()),
    );

    await _tap(
      tester,
      find.byKey(const ValueKey('attendance-remove-player-88')),
    );
    expect(find.text('Gerrit Gast van de lijst halen?'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('attendance-confirm-cancel')));
    expect(http.requestsTo('DELETE $_base/guests/88'), isEmpty);

    await _tap(
      tester,
      find.byKey(const ValueKey('attendance-remove-player-88')),
    );
    await _tap(tester, find.byKey(const ValueKey('attendance-confirm-ok')));

    expect(http.requestsTo('DELETE $_base/guests/88'), hasLength(1));
    expect(find.text('Gast verwijderd'), findsOneWidget);
  });

  testWidgets('activiteit: aanwezige staf telt op in Aanwezig met chipje', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(
        _index,
        200,
        AttendanceFixtures.attendance(
          type: 'activity',
          title: 'Teamuitje',
          rows: [
            AttendanceFixtures.row(
              playerId: 37,
              name: 'Kees Jansen',
              status: 'present',
            ),
            AttendanceFixtures.row(
              kind: 'staff',
              userId: 51,
              name: 'Trainer Tom',
              status: 'present',
            ),
            AttendanceFixtures.row(
              playerId: 88,
              name: 'Gerrit Gast',
              isGuest: true,
              status: 'present',
            ),
          ],
        ),
      ),
    );

    final present = find.byKey(const ValueKey('event-count-present'));
    // 1 speler + 1 staf + 1 gast.
    expect(
      find.descendant(of: present, matching: find.text('3')),
      findsOneWidget,
    );
    expect(find.text('1 STAF'), findsOneWidget);
    expect(find.text('1 GAST'), findsOneWidget);
  });

  testWidgets('training: staf zit niet in het aanwezig-getal', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 200, AttendanceFixtures.attendance()),
    );

    expect(find.byKey(const ValueKey('event-count-staff-chip')), findsNothing);
    expect(find.byKey(const ValueKey('event-count-guests-chip')), findsWidgets);
  });

  group('iedereen die nog open staat op aanwezig', () {
    Map<String, dynamic> list() => AttendanceFixtures.attendance(
      rows: [
        AttendanceFixtures.row(
          playerId: 1,
          name: 'Al Afwezig',
          status: 'absent',
        ),
        AttendanceFixtures.row(playerId: 2, name: 'Bas Open'),
        AttendanceFixtures.row(playerId: 3, name: 'Cas Open'),
        AttendanceFixtures.row(
          playerId: 4,
          name: 'Dirk Dag',
          standingAbsent: true,
        ),
        AttendanceFixtures.row(playerId: 5, name: 'Eva Eerst', isInjured: true),
        AttendanceFixtures.row(
          playerId: 6,
          name: 'Fem Fijn',
          vacationNote: 'Weg',
        ),
        AttendanceFixtures.row(kind: 'staff', userId: 51, name: 'Trainer Tom'),
      ],
    );
    final button = find.byKey(const ValueKey('attendance-all-present'));

    testWidgets('na bevestigen, en alleen wie niets had gezegd', (
      tester,
    ) async {
      final (_, http) = await _open(
        tester,
        setup: (http) {
          http.on(_index, 200, list());
          for (var i = 1; i <= 6; i++) {
            http.on(
              'PATCH $_base/attendance/$i',
              200,
              AttendanceFixtures.saved(playerId: i),
            );
          }
        },
      );
      List<String> saved() => [
        for (final r in http.requests)
          if (r.method == 'PATCH') r.path.split('/').last,
      ];

      expect(find.text('Wie nog open staat: aanwezig (2)'), findsOneWidget);
      await _tap(tester, button);
      expect(find.text('2 spelers op aanwezig zetten?'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('attendance-confirm-cancel')),
      );
      expect(saved(), isEmpty);

      await _tap(tester, button);
      await _tap(tester, find.byKey(const ValueKey('attendance-confirm-ok')));
      expect(saved(), ['2', '3']);
      expect(button, findsNothing);
    });

    testWidgets('valt de verbinding weg, dan blijft de rest open', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) => http
          ..on(_index, 200, list())
          ..on(
            'PATCH $_base/attendance/2',
            200,
            AttendanceFixtures.saved(playerId: 2),
          )
          ..on('PATCH $_base/attendance/3', 500, {'message': 'Kapot'}),
      );
      await _tap(tester, button);
      await _tap(tester, find.byKey(const ValueKey('attendance-confirm-ok')));
      expect(find.text('Opslaan mislukt'), findsOneWidget);
      // One left: that is a single tap in the list.
      expect(button, findsNothing);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    });
  });
}
