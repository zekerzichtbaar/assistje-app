import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/features/agenda/presentation/widgets/rsvp_fx.dart';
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

/// Het rondje [status] (de agenda-rondjes, `b4-rsvp-…`) in de kaart van [row].
Finder _answer(String row, String status) => find.descendant(
  of: find.byKey(ValueKey('attendance-row-$row')),
  matching: find.byKey(ValueKey('b4-rsvp-$status')),
);

/// Staat het rondje aan (de `selected`-vlag van zijn Semantics)?
bool _selected(WidgetTester tester, String row, String status) => tester
    .widget<Semantics>(
      find
          .ancestor(of: _answer(row, status), matching: find.byType(Semantics))
          .first,
    )
    .properties
    .selected!;

/// Is het rondje te tikken?
bool _tappable(WidgetTester tester, String row, String status) =>
    tester.widget<GestureDetector>(_answer(row, status)).onTap != null;

/// Ploft het rondje net (de plof-animatie staat eromheen)?
bool _popping(String row, String status) => find
    .descendant(
      of: _answer(row, status),
      matching: find.byWidgetPredicate(
        (w) => w is TweenAnimationBuilder && '${w.key}'.contains('rsvp-pop'),
      ),
    )
    .evaluate()
    .isNotEmpty;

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
    expect(_selected(tester, 'player-37', 'present'), isTrue);
    expect(_selected(tester, 'player-37', 'absent'), isFalse);
    expect(_answer('player-37', 'nonplay'), findsOneWidget);
    expect(_answer('player-37', 'pending'), findsNothing);
    expect(_selected(tester, 'player-42', 'absent'), isTrue);
    // Openstaand: niets gekozen.
    for (final s in ['present', 'absent', 'nonplay']) {
      expect(_selected(tester, 'player-43', s), isFalse);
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
    expect(_selected(tester, 'player-43', 'present'), isTrue);
    expect(_popping('player-43', 'present'), isTrue);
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
    expect(_selected(tester, 'player-37', 'absent'), isTrue);
    expect(_popping('player-37', 'absent'), isTrue);
    expect(
      find.descendant(
        of: _answer('player-37', 'absent'),
        matching: find.byType(RsvpBurst),
      ),
      findsNothing,
    );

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
    expect(_selected(tester, 'staff-51', 'present'), isFalse);
  });

  testWidgets('geblesseerd: een pleistertje achter de naam', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(
        _index,
        200,
        AttendanceFixtures.attendance(
          rows: [
            AttendanceFixtures.row(playerId: 37, name: 'Bram', isInjured: true),
            AttendanceFixtures.row(playerId: 42, name: 'Kees'),
          ],
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('attendance-injured-player-37')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('attendance-injured-player-42')),
      findsNothing,
    );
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
    expect(_tappable(tester, 'player-37', 'absent'), isFalse);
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
