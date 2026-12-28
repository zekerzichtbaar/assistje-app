import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'stats_fixtures.dart';

const _stats = 'GET /teams/3/stats';

Map<String, dynamic> _membership(
  Map<String, dynamic> sport, {
  Map<String, bool> features = const {'stats': true},
}) => {...ApiFixtures.membership(features: features), 'sport': sport};

/// Start ingelogd, zet `/stats` klaar en opent de tab.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? sport,
  Map<String, bool> features = const {'stats': true},
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [
      _membership(sport ?? StatsFixtures.footballSport(), features: features),
    ],
    setup: (http) {
      http.on(_stats, 200, StatsFixtures.response());
      setup?.call(http);
    },
  );
  container.read(routerProvider).go(AppRoutes.stats);
  await pumpUntilFound(tester, find.byKey(const ValueKey('stats-screen')));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _tile(String kind, int playerId) =>
    find.byKey(ValueKey('stats-tile-$kind-$playerId'));

void main() {
  testWidgets('voetbal: titel, rijen, doelpunt-, minuten- en vlagtegels', (
    tester,
  ) async {
    await _open(tester);

    expect(currentTitle(tester), 'Statistieken');
    expect(find.byKey(const ValueKey('stats-row-14')), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-row-22')), findsOneWidget);
    expect(_tile('goals', 14), findsOneWidget);
    expect(_tile('assists', 14), findsOneWidget);
    expect(_tile('minutes', 14), findsOneWidget);
    expect(_tile('flag', 14), findsOneWidget);
    expect(_tile('matches', 14), findsNothing);
    expect(find.text('MIN · 8 W.'), findsOneWidget);
    expect(find.text('MIN VLAG · 1×'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('stats-title-top_scorer')),
      findsOneWidget,
    );
    expect(find.text('Topscorer'), findsOneWidget);
    // Kaarten: Sam geel, Joris rood.
    expect(find.byKey(const ValueKey('stats-yellow-14')), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-red-22')), findsOneWidget);
    // Sorteerkeuzes volgen de sport (in de sheet achter de sorteerknop).
    await _tap(tester, find.byKey(const ValueKey('stats-sort-picker')));
    expect(find.byKey(const ValueKey('stats-sort-goals')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('stats-sort-flagMinutes')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('stats-sort-trainingPoints')),
      findsNothing,
    );
    // Mijn rij is gemarkeerd.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('stats-row-14')),
        matching: find.byKey(const ValueKey('stats-me-badge')),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('stats-me-badge')), findsOneWidget);
  });

  testWidgets('volleybal (sets): geen doelpunten, minuten, vlag of kaarten', (
    tester,
  ) async {
    await _open(
      tester,
      sport: StatsFixtures.volleyballSport(),
      features: const {'stats': true, 'training_points': true},
    );

    expect(_tile('goals', 14), findsNothing);
    expect(_tile('assists', 14), findsNothing);
    expect(_tile('minutes', 14), findsNothing);
    expect(_tile('flag', 14), findsNothing);
    expect(_tile('matches', 14), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-yellow-14')), findsNothing);
    expect(find.byKey(const ValueKey('stats-red-22')), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('stats-sort-picker')));
    expect(find.byKey(const ValueKey('stats-sort-goals')), findsNothing);
    expect(find.byKey(const ValueKey('stats-sort-minutes')), findsNothing);
    expect(
      find.byKey(const ValueKey('stats-sort-minutesPerMatch')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('stats-sort-trainingPoints')),
      findsOneWidget,
    );
  });

  testWidgets('hockey: doelpunten met de sportterm, geen vlag', (tester) async {
    await _open(tester, sport: StatsFixtures.hockeySport());

    expect(_tile('goals', 14), findsOneWidget);
    expect(_tile('flag', 14), findsNothing);
    expect(find.text('DOELPUNTEN'), findsWidgets);
  });

  testWidgets('sorteren op assists zet Joris bovenaan met medaille', (
    tester,
  ) async {
    await _open(tester);

    double top(int id) =>
        tester.getTopLeft(find.byKey(ValueKey('stats-row-$id'))).dy;
    expect(top(14), lessThan(top(22)));

    await _tap(tester, find.byKey(const ValueKey('stats-sort-picker')));
    await _tap(tester, find.byKey(const ValueKey('stats-sort-assists')));

    // De knop zegt de nieuwe keuze, met "Sorteren:" ervoor.
    expect(find.text('Sorteren: Assists'), findsOneWidget);
    expect(top(22), lessThan(top(14)));
    expect(find.text('🥇'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('stats-metric-22'))).data,
      '5',
    );
  });

  testWidgets('min. per wedstrijd: minste bovenaan, geen medaille', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(
        _stats,
        200,
        StatsFixtures.response({
          'rows': [
            StatsFixtures.samRow(),
            StatsFixtures.joriRow(),
            StatsFixtures.samRow({
              'player_id': 31,
              'name': 'Bram',
              'matches_present': 0,
              'minutes_per_match': 0,
            }),
          ],
        }),
      ),
    );

    double top(int id) =>
        tester.getTopLeft(find.byKey(ValueKey('stats-row-$id'))).dy;
    await _tap(tester, find.byKey(const ValueKey('stats-sort-picker')));
    final sort = find.byKey(const ValueKey('stats-sort-minutesPerMatch'));
    expect(find.text('Minste speeltijd'), findsOneWidget);
    await _tap(tester, sort);

    expect(top(22), lessThan(top(14)));
    expect(top(14), lessThan(top(31)));
    expect(find.text('🥇'), findsNothing);
    String metric(int id) =>
        tester.widget<Text>(find.byKey(ValueKey('stats-metric-$id'))).data!;
    expect(metric(14), '68 min · 9×');
    expect(metric(22), '67 min · 6×');
    expect(metric(31), '–');
  });

  testWidgets('venster en seizoen wisselen vragen de server opnieuw', (
    tester,
  ) async {
    final (_, http) = await _open(tester);

    await _tap(tester, find.byKey(const ValueKey('stats-window')));
    await _tap(tester, find.byKey(const ValueKey('stats-scope-5')));
    expect(http.requestsTo(_stats).last.options.uri.queryParameters, {
      'window': '5',
    });

    await _tap(tester, find.byKey(const ValueKey('stats-season-picker')));
    await _tap(tester, find.byKey(const ValueKey('stats-season-3')));
    expect(http.requestsTo(_stats).last.options.uri.queryParameters, {
      'window': '5',
      'season': '3',
    });
  });

  testWidgets('periodekiezer: badge-periodes onder Seizoen, vorm eronder', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(
        _stats,
        200,
        StatsFixtures.response({
          'periods': [
            {'id': 7, 'name': 'Periode 1', 'is_closed': true},
            {'id': 8, 'name': 'Periode 2', 'is_closed': false},
          ],
        }),
      ),
    );
    // Licht: de filterknop toont alleen de keuze.
    expect(find.text('Heel seizoen'), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('stats-window')));
    expect(find.text('SEIZOEN'), findsOneWidget);
    expect(find.text('VORM'), findsOneWidget);
    expect(find.text('Periode 1 (afgesloten)'), findsOneWidget);

    http.on(
      'GET /teams/3/stats',
      200,
      StatsFixtures.response({
        'period_id': 8,
        'periods': [
          {'id': 7, 'name': 'Periode 1', 'is_closed': true},
          {'id': 8, 'name': 'Periode 2', 'is_closed': false},
        ],
      }),
    );
    await _tap(tester, find.byKey(const ValueKey('stats-scope-period-8')));
    expect(http.requestsTo(_stats).last.options.uri.queryParameters, {
      'period': '8',
    });
    expect(find.text('Periode 2'), findsOneWidget);
  });

  testWidgets('vorm: een stipje per event, oud naar nieuw', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(
        _stats,
        200,
        StatsFixtures.response({
          'rows': [
            {
              'player_id': 14,
              'name': 'Sam',
              'recent_form': [
                {'event_id': 1, 'type': 'match', 'status': 'present'},
                {'event_id': 2, 'type': 'training', 'status': 'absent'},
                {'event_id': 3, 'type': 'match', 'status': 'pending'},
              ],
            },
          ],
        }),
      ),
    );
    final dots = find.descendant(
      of: find.byKey(const ValueKey('stats-form-14')),
      matching: find.byType(Container),
    );
    expect(dots, findsNWidgets(3));
  });

  testWidgets('tik op een speler opent /players/:id', (tester) async {
    final (container, _) = await _open(tester);

    await _tap(tester, find.byKey(const ValueKey('stats-row-22')));

    expect(container.read(routerProvider).state.uri.path, '/players/22');
  });

  testWidgets('lege lijst toont de lege staat', (tester) async {
    await _open(
      tester,
      setup: (http) =>
          http.on(_stats, 200, StatsFixtures.response({'rows': <Object>[]})),
    );

    expect(find.byKey(const ValueKey('stats-empty')), findsOneWidget);
    expect(find.text('Nog geen statistieken'), findsOneWidget);
  });

  testWidgets('fout met opnieuw proberen; titel blijft staan', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(_stats, 500, {'message': 'Kapot'}),
    );

    expect(find.byKey(const ValueKey('stats-error')), findsOneWidget);
    expect(find.text('Kapot'), findsOneWidget);
    expect(currentTitle(tester), 'Statistieken');

    http.on(_stats, 200, StatsFixtures.response());
    await _tap(tester, find.byKey(const ValueKey('stats-retry')));

    expect(find.byKey(const ValueKey('stats-error')), findsNothing);
    expect(find.byKey(const ValueKey('stats-row-14')), findsOneWidget);
  });

  testWidgets('404 (feature uit): de titel zegt het, geen opnieuw proberen', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(_stats, 404, {'message': 'Not Found'}),
    );

    expect(find.byKey(const ValueKey('stats-error')), findsOneWidget);
    expect(find.text('Statistieken staan uit'), findsOneWidget);
    expect(
      find.text(
        'Dit team houdt geen statistieken bij. De trainer kan ze aanzetten '
        'bij Instellingen.',
      ),
      findsOneWidget,
    );
    // Nog eens tikken helpt niet: geen "laden mislukt" en geen knop.
    expect(find.text('Statistieken laden mislukt'), findsNothing);
    expect(find.byKey(const ValueKey('stats-retry')), findsNothing);
    expect(find.text('Opnieuw proberen'), findsNothing);
    expect(currentTitle(tester), 'Statistieken');
  });
}
