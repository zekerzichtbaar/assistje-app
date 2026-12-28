import 'dart:async';

import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/agenda/application/agenda_controller.dart';
import 'package:assistje/features/agenda/presentation/agenda_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

const _tabs = ValueKey('agenda-tabs');

AgendaTab _selectedTab(WidgetTester tester) =>
    tester.widget<AppTabPills<AgendaTab>>(find.byKey(_tabs)).selected;

Map<String, dynamic> _withTask() => ApiFixtures.agendaResponse(
  myTasks: [
    ApiFixtures.agendaDuty(
      dutyId: 77,
      eventId: null,
      matchBound: false,
      title: 'Kantinedienst',
    ),
  ],
);

void main() {
  group('kop: minder knoppen', () {
    testWidgets('trainer: kalender en plus, geen beker', (tester) async {
      await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership(role: 'trainer')],
        agenda: ApiFixtures.agendaResponse(),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('agenda-new-event')), findsOneWidget);
      expect(find.byKey(const ValueKey('agenda-calendar')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('agenda-schedule-import')),
        findsNothing,
      );
      expect(find.byIcon(PhosphorIconsDuotone.trophy), findsNothing);
    });

    testWidgets('de kalender heeft geen plusje', (tester) async {
      await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership()],
        agenda: ApiFixtures.agendaResponse(),
      );
      await tester.pumpAndSettle();

      final icon = tester.widget<AppIcon>(
        find.descendant(
          of: find.byKey(const ValueKey('agenda-calendar')),
          matching: find.byType(AppIcon),
        ),
      );
      expect(icon.icon, PhosphorIconsDuotone.calendar);
      expect(icon.icon, isNot(PhosphorIconsDuotone.calendarPlus));
    });

    testWidgets('plus: de sheet met beide keuzes; wegtikken doet niets', (
      tester,
    ) async {
      await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership(role: 'trainer')],
        agenda: ApiFixtures.agendaResponse(),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('agenda-new-event')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('agenda-add-plan')), findsOneWidget);
      expect(find.byKey(const ValueKey('agenda-add-import')), findsOneWidget);
      expect(
        find.text('Een training, wedstrijd of activiteit'),
        findsOneWidget,
      );
      expect(
        find.text('Alle wedstrijden van de bond in één keer'),
        findsOneWidget,
      );

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('agenda-add-sheet')), findsNothing);
      expect(find.byKey(const ValueKey('schedule-import-sheet')), findsNothing);
      expect(find.byKey(const ValueKey('schedule-form')), findsNothing);
      expect(find.byKey(const ValueKey('agenda-screen')), findsOneWidget);
    });
  });

  group('Mijn diensten', () {
    testWidgets('team zonder diensten en niets voor jou: geen tabblad', (
      tester,
    ) async {
      await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership()],
        agenda: ApiFixtures.agendaResponse(),
      );
      await tester.pumpAndSettle();

      expect(find.text('AANKOMEND'), findsOneWidget);
      expect(find.text('VERLEDEN'), findsOneWidget);
      expect(find.text('MIJN DIENSTEN'), findsNothing);
      expect(find.text('MIJN TAKEN'), findsNothing);
    });

    testWidgets('team met diensten: tabblad Mijn diensten', (tester) async {
      await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership(hasDuties: true)],
        agenda: ApiFixtures.agendaResponse(),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('MIJN DIENSTEN'));
      await tester.pumpAndSettle();
      expect(_selectedTab(tester), AgendaTab.tasks);
      expect(find.byKey(const ValueKey('agenda-no-tasks')), findsOneWidget);
    });

    testWidgets('zonder diensten-vlag, wel een dienst voor jou: tabblad', (
      tester,
    ) async {
      await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership()],
        agenda: _withTask(),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('MIJN DIENSTEN'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('task-duty-77')), findsOneWidget);
    });

    testWidgets('tabblad valt weg terwijl gekozen: terug naar Aankomend', (
      tester,
    ) async {
      final (container, backend) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership()],
        agenda: _withTask(),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('MIJN DIENSTEN'));
      await tester.pumpAndSettle();
      expect(_selectedTab(tester), AgendaTab.tasks);

      // De dienst is afgevinkt: na verversen staat er niets meer voor jou.
      backend.http.on('GET /teams/3/agenda', 200, ApiFixtures.agendaResponse());
      unawaited(container.read(agendaControllerProvider(3).notifier).refresh());
      await tester.pumpAndSettle();

      expect(find.text('MIJN DIENSTEN'), findsNothing);
      expect(_selectedTab(tester), AgendaTab.upcoming);
      expect(find.byKey(const ValueKey('e-412')), findsOneWidget);
    });

    testWidgets('teamwissel naar een team zonder diensten: Aankomend', (
      tester,
    ) async {
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [
          ApiFixtures.membership(hasDuties: true),
          ApiFixtures.membership(teamId: 5, name: 'Vogels JO11-2'),
        ],
        agenda: ApiFixtures.agendaResponse(),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('MIJN DIENSTEN'));
      await tester.pumpAndSettle();
      expect(_selectedTab(tester), AgendaTab.tasks);

      unawaited(container.read(currentTeamIdProvider.notifier).select(5));
      await tester.pumpAndSettle();

      expect(find.text('MIJN DIENSTEN'), findsNothing);
      expect(_selectedTab(tester), AgendaTab.upcoming);
    });
  });
}
