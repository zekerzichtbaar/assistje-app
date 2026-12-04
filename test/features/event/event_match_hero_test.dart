import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/event/data/models/event_detail_models.dart';
import 'package:assistje/features/event/presentation/widgets/event_match_hero.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'event_fixtures.dart';

// Het veld bovenaan een wedstrijd in de nieuwe stijl (`MatchHeroField` in
// vogels3 `Pages/Player/EventDetail.tsx`, `MatchField large`).

const _kickoff = '2099-10-11T14:30:00+02:00';

/// Tijd zoals het toestel hem toont (CI draait in UTC).
String _local(String iso) =>
    DateFormat('HH:mm').format(DateTime.parse(iso).toLocal());

Finder _key(String key) => find.byKey(ValueKey(key));

String _tile(WidgetTester tester, String key) => tester
    .widget<Text>(find.descendant(of: _key(key), matching: find.byType(Text)))
    .data!;

Future<void> _pump(WidgetTester tester, EventDetail event) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light('#006837', design: AppDesign.next),
      locale: const Locale('nl'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: EventMatchHero(event: event, teamName: 'Vogels 3'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

EventDetail _match({
  int? homeScore,
  int? awayScore,
  LiveState? live,
  String? competition = 'league',
}) => EventDetail(
  id: 412,
  type: EventType.match,
  startsAt: DateTime.parse(_kickoff),
  meetAt: DateTime.parse('2099-10-11T13:15:00+02:00'),
  isHome: false,
  competition: competition,
  homeTeam: 'Arnhemia 2',
  awayTeam: 'Vogels 3',
  homeScore: homeScore,
  awayScore: awayScore,
  live: live,
);

void main() {
  setUpAll(() => initializeDateFormatting('nl'));

  testWidgets('vóór de aftrap: de aftraptijd in één tegel', (tester) async {
    await _pump(tester, _match());

    expect(_key('match-field'), findsOneWidget);
    expect(_tile(tester, 'match-field-kickoff'), _local(_kickoff));
    expect(_key('match-field-home'), findsNothing);
    expect(_key('match-field-away'), findsNothing);
    expect(find.text('AFTRAP'), findsOneWidget);
    // Een competitiewedstrijd krijgt geen label; de verzameltijd staat eronder.
    expect(_key('match-field-label'), findsNothing);
    expect(
      find.textContaining('Verzamelen ${_local('2099-10-11T13:15:00+02:00')}'),
      findsOneWidget,
    );
    // Uit: de tegenstander thuis met initialen, wij met de ring.
    expect(
      find.descendant(
        of: _key('match-field-opponent'),
        matching: find.text('AR'),
      ),
      findsOneWidget,
    );
    expect(_key('match-field-own'), findsOneWidget);
  });

  testWidgets('met stand: twee tegels en "Eindstand" erboven', (tester) async {
    await _pump(
      tester,
      _match(
        homeScore: 2,
        awayScore: 3,
        competition: 'cup',
        live: LiveState(
          endedAt: DateTime.parse('2099-10-11T16:20:00+02:00'),
          periodEnds: const [45, 90],
          resultSuffix: 'n.v.',
        ),
      ),
    );

    expect(_tile(tester, 'match-field-home'), '2');
    expect(_tile(tester, 'match-field-away'), '3');
    expect(_key('match-field-kickoff'), findsNothing);
    expect(find.text('EINDSTAND'), findsOneWidget);
    expect(find.text('NA VERLENGING'), findsOneWidget);
    expect(find.text('BEKER'), findsOneWidget);
  });

  test('opponent_logo uit de API komt op het detailmodel', () {
    final event = EventDetail.fromJson(
      EventFixtures.eventDetailData({
        'opponent_logo': 'https://example.test/logo.png',
      }),
    );
    expect(event.opponentLogo, 'https://example.test/logo.png');
    expect(event.isHome, isFalse);
  });

  testWidgets('wedstrijddetail: het veld bovenaan, de datum niet dubbel', (
    tester,
  ) async {
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [ApiFixtures.membership()],
      design: AppDesign.next,
      setup: (http) => http.on(
        'GET /teams/3/events/412',
        200,
        EventFixtures.eventDetail({'starts_at': _kickoff}),
      ),
    );
    unawaited(container.read(routerProvider).push(AppRoutes.event(412)));
    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey('event-detail-screen')),
    );
    await tester.pumpAndSettle();

    expect(_key('event-match-hero'), findsOneWidget);
    expect(_tile(tester, 'match-field-kickoff'), _local(_kickoff));
    // De datum staat in de kaart met het veld, niet nog eens in de info.
    expect(_key('event-date'), findsNothing);
    expect(_key('event-match-hero-date'), findsOneWidget);
  });
}
