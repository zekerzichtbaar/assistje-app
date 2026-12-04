import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:assistje/features/agenda/presentation/widgets/event_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

// De agenda in de nieuwe stijl: ontwerp B4 uit vogels3
// `Components/Agenda/AgendaParts.tsx`. De app is altijd nieuw; de klassieke
// tak (EventCard) bestaat nog tot de agenda-tests zijn overgezet.

const _rsvpRoute = 'PATCH /teams/3/events/412/attendance';

/// Tijd zoals het toestel hem toont (CI draait in UTC).
String _local(String iso) =>
    DateFormat('HH:mm').format(DateTime.parse(iso).toLocal());

Finder _inRow(Finder finder) =>
    find.descendant(of: find.byType(B4EventRow), matching: finder);

void main() {
  setUpAll(() => initializeDateFormatting('nl'));

  final player = ApiFixtures.membership();

  testWidgets('klassieke tak: de oude kaart, geen dagkoppen', (tester) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EventCard), findsOneWidget);
    expect(find.byType(B4EventRow), findsNothing);
    expect(find.byType(AgendaDayHeader), findsNothing);
    expect(find.text('Aankomend'), findsOneWidget);
  });

  testWidgets('next: dagkop, wedstrijdveld, aanwezig en drie rondjes', (
    tester,
  ) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      design: AppDesign.next,
      agenda: ApiFixtures.agendaResponse(
        upcoming: [
          ApiFixtures.agendaEvent(),
          ApiFixtures.agendaEvent(
            id: 413,
            type: 'training',
            title: 'Training',
            startsAt: '2099-10-11T20:00:00+02:00',
          ),
        ],
        upcomingDuties: const [],
        birthdays: const [],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EventCard), findsNothing);
    expect(find.byType(B4EventRow), findsNWidgets(2));
    // Twee events op één dag: één kop.
    expect(find.byType(AgendaDayHeader), findsOneWidget);
    expect(find.byType(B4MatchField), findsOneWidget);
    // Segmenten in smalle hoofdletters.
    expect(find.text('AANKOMEND'), findsOneWidget);
    // Aftrap in het bordje, de ploegen op het veld.
    expect(find.text('AFTRAP'), findsOneWidget);
    expect(find.text(_local('2099-10-11T14:30:00+02:00')), findsOneWidget);
    expect(find.text('Arnhemia 2'), findsOneWidget);
    // Spelers plus gasten, en nog niet gereageerd.
    expect(find.text('8 aanwezig'), findsNWidgets(2));
    expect(find.text('Jij nog niet'), findsNWidgets(2));
    // De training: tijd en soort links.
    expect(find.text(_local('2099-10-11T20:00:00+02:00')), findsOneWidget);
    expect(find.text('TRAINING'), findsOneWidget);
    expect(
      _inRow(find.byKey(const ValueKey('b4-rsvp-present'))),
      findsNWidgets(2),
    );
  });

  testWidgets('next: aanwezig tikken telt direct mee', (tester) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      design: AppDesign.next,
      agenda: ApiFixtures.agendaResponse(
        upcomingDuties: const [],
        birthdays: const [],
      ),
      setup: (http) => http.on(
        _rsvpRoute,
        200,
        ApiFixtures.attendanceResponse(status: 'present', reason: null),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(_inRow(find.byKey(const ValueKey('b4-rsvp-present'))));
    await tester.pumpAndSettle();

    expect(find.text('9 aanwezig'), findsOneWidget);
    expect(find.text('Jij nog niet'), findsNothing);
    expect(find.text('4 open'), findsOneWidget);
  });
}
