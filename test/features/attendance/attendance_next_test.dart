import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/features/attendance/presentation/widgets/attendance_row_tile.dart';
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

Map<String, dynamic> _trainer() => {
  ...ApiFixtures.membership(role: 'trainer'),
  'sport': {
    'key': 'football',
    'positions': {'K': 'Keeper', 'A': 'Aanvaller', 'MF': 'Middenvelder'},
  },
};

/// Opent de aanwezigheid in de nieuwe stijl.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [_trainer()],
    setup: setup,
    design: AppDesign.next,
  );
  unawaited(
    container.read(routerProvider).push('${AppRoutes.event(412)}/attendance'),
  );
  await pumpUntilFound(tester, find.byKey(const ValueKey('attendance-screen')));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder _answer(String row, String status) =>
    find.byKey(ValueKey('attendance-answer-$row-$status'));

AttendanceAnswerPill _pill(WidgetTester tester, String row, String status) =>
    tester.widget<AttendanceAnswerPill>(_answer(row, status));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('één lijst met antwoordknoppen en de plusknop in de kop', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 200, AttendanceFixtures.attendance()),
    );

    expect(find.byKey(const ValueKey('event-responses')), findsOneWidget);
    expect(find.byKey(const ValueKey('attendance-list')), findsOneWidget);
    // Geen groepen per antwoord en geen tik-uitleg zoals in klassiek.
    expect(
      find.byKey(const ValueKey('attendance-group-present')),
      findsNothing,
    );
    expect(
      find.text('Tik op iemand om zijn aanwezigheid door te geven.'),
      findsNothing,
    );
    // De plusknop staat naast de eventnaam.
    expect(find.byKey(const ValueKey('attendance-add-guest')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('attendance-event-title')),
      findsOneWidget,
    );

    // Iedereen heeft drie knoppen; het gekozen antwoord staat aan.
    expect(_pill(tester, 'player-37', 'present').selected, isTrue);
    expect(_pill(tester, 'player-37', 'absent').selected, isFalse);
    expect(_answer('player-37', 'nonplay'), findsOneWidget);
    expect(_answer('player-37', 'pending'), findsNothing);
    expect(_pill(tester, 'player-42', 'absent').selected, isTrue);
    // Openstaand: niets gekozen.
    for (final s in ['present', 'absent', 'nonplay']) {
      expect(_pill(tester, 'player-43', s).selected, isFalse);
    }
    expect(_answer('staff-51', 'present'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('attendance-remove-player-88')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('attendance-remove-player-37')),
      findsNothing,
    );
  });

  testWidgets('één tik zet het antwoord; aanwezig ploft met streepjes', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, AttendanceFixtures.attendance())
        ..on(
          'PATCH $_base/attendance/43',
          200,
          AttendanceFixtures.saved(playerId: 43),
        )
        ..on(
          'PATCH $_base/attendance/37',
          200,
          AttendanceFixtures.saved(status: 'absent'),
        ),
    );

    await _tap(tester, _answer('player-43', 'present'));
    expect(http.requestsTo('PATCH $_base/attendance/43').single.body, {
      'status': 'present',
    });
    expect(_pill(tester, 'player-43', 'present').selected, isTrue);
    expect(_pill(tester, 'player-43', 'present').playing, isTrue);
    expect(
      find.descendant(
        of: _answer('player-43', 'present'),
        matching: find.byKey(const ValueKey('rsvp-burst-1')),
      ),
      findsOneWidget,
    );

    // Afwezig: wel de plof, geen streepjes.
    await _tap(tester, _answer('player-37', 'absent'));
    expect(http.requestsTo('PATCH $_base/attendance/37').single.body, {
      'status': 'absent',
    });
    expect(_pill(tester, 'player-37', 'absent').selected, isTrue);
    expect(_pill(tester, 'player-37', 'absent').playing, isTrue);
    expect(_pill(tester, 'player-43', 'present').playing, isFalse);
    expect(find.byKey(const ValueKey('rsvp-burst-2')), findsNothing);

    // Nog eens op het gekozen antwoord: geen verzoek.
    await _tap(tester, _answer('player-37', 'absent'));
    expect(http.requestsTo('PATCH $_base/attendance/37'), hasLength(1));
  });

  testWidgets('mislukt: fouttoast en het oude antwoord terug', (tester) async {
    await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, AttendanceFixtures.attendance())
        ..on('PATCH $_base/attendance/staff/51', 403, {
          'message': 'De aanvang is geweest.',
        }),
    );

    await _tap(tester, _answer('staff-51', 'present'));
    expect(find.text('Opslaan lukte niet'), findsOneWidget);
    expect(find.text('De aanvang is geweest.'), findsOneWidget);
    expect(_pill(tester, 'staff-51', 'present').selected, isFalse);
  });

  testWidgets('activiteit: geen kijken-knop', (tester) async {
    await _open(
      tester,
      setup: (http) =>
          http.on(_index, 200, AttendanceFixtures.attendance(type: 'activity')),
    );

    expect(_answer('player-37', 'present'), findsOneWidget);
    expect(_answer('player-37', 'absent'), findsOneWidget);
    expect(_answer('player-37', 'nonplay'), findsNothing);
  });

  testWidgets('afgelast: knoppen staan stil, geen plusknop', (tester) async {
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
    expect(find.byKey(const ValueKey('attendance-add-guest')), findsNothing);
    expect(_pill(tester, 'player-37', 'absent').onTap, isNull);
    expect(
      find.byKey(const ValueKey('attendance-remove-player-88')),
      findsNothing,
    );
  });

  testWidgets('plusknop opent het gast-sheet', (tester) async {
    await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, AttendanceFixtures.attendance())
        ..on('GET $_base/guests/options', 200, AttendanceFixtures.options()),
    );

    await _tap(tester, find.byKey(const ValueKey('attendance-add-guest')));
    expect(find.byKey(const ValueKey('guest-options')), findsOneWidget);
    expect(find.text('Gijs Gast'), findsOneWidget);
  });
}
